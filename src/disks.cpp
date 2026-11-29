#include "disks.h"

#include "storagefiles.h"
#include "zxemulator.h"
#include "zxsettings.h"
#ifdef Q_OS_ANDROID
#include "androidintegration.h"
#include "contenturi.h"
#endif

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QScopeGuard>
#include <QTemporaryFile>
#include <QUrl>

#include <zxkit/core/Exception.h>

#include <algorithm>
#include <optional>
#include <span>
#include <string_view>

using namespace Qt::StringLiterals;
using namespace std::literals;

namespace {

QByteArray diskDigest(std::span<const uint8_t> bytes)
{
    return QCryptographicHash::hash(
            QByteArrayView(reinterpret_cast<const char *>(bytes.data()), qsizetype(bytes.size())),
            QCryptographicHash::Sha256);
}

} // namespace

Disks::Disks(ZxEmulator *parent) : QObject{ parent }, m_zxEmulator(parent)
{
    connect(m_zxEmulator->settings(), &ZxSettings::currentMachineChanged, this,
            &Disks::updateCount);
    // ZxEmulator creates the engine after its members
    QMetaObject::invokeMethod(this, &Disks::updateCount, Qt::QueuedConnection);
}

int Disks::count() const
{
    return m_count;
}

void Disks::updateCount()
{
    const int count = int(m_zxEmulator->emulator().readLock()->diskDriveCount());
    if (m_count == count)
        return;
    m_count = count;
    emit countChanged();
}

void Disks::insertDisk(int idx, const QString &path)
{
    if (idx < 0 || idx >= count())
        return;
    m_zxEmulator->setPaused(true);
    const auto resume = qScopeGuard([this] { m_zxEmulator->setPaused(false); });
    if (!flush(idx))
        return;
    QFile file(path);
    QString name;
    bool opened = false;
#ifdef Q_OS_ANDROID
    if (ContentUri::isContent(path)) {
        const QUrl url(path);
        name = AndroidIntegration::displayName(url);
        opened = AndroidIntegration::openDocument(url, file);
    } else
#endif
    {
        name = QFileInfo(path).fileName();
        opened = file.open(QIODevice::ReadOnly);
    }
    if (!opened) {
        m_zxEmulator->showMessage(tr("Can't open %1").arg(path), ZxEmulator::Error);
        return;
    }
    // Read the file before locking the emulator
    const auto data = file.readAll();
    if (file.error() != QFileDevice::NoError) {
        m_zxEmulator->showMessage(tr("Can't read '%1': %2").arg(name, file.errorString()),
                                  ZxEmulator::Error);
        return;
    }
    const std::span<const uint8_t> bytes(reinterpret_cast<const uint8_t *>(data.constData()),
                                         std::size_t(data.size()));
    try {
        {
            auto emulator = m_zxEmulator->emulator().writeLock();
            emulator->insertDisk(std::size_t(idx), bytes, QFileInfo(name).suffix().toStdString());
        }
        setSource(idx, name, path, bytes);
        if (idx == 0 && m_zxEmulator->settings()->autoLoad()) {
            auto emulator = m_zxEmulator->emulator().writeLock();
            emulator->autoBootDisk();
        }
        if (idx == 0)
            m_zxEmulator->setLoadedGame(name);
        m_zxEmulator->showMessage(tr("'%1' inserted into drive %2:").arg(name, QChar(u'A' + idx)));
    } catch (const std::exception &e) {
        m_zxEmulator->showMessage(
                tr("Can't insert '%1': %2").arg(name, QString::fromUtf8(e.what())),
                ZxEmulator::Error);
    }
}

void Disks::ejectDisk(int idx)
{
    if (idx < 0 || idx >= count())
        return;
    m_zxEmulator->setPaused(true);
    const auto resume = qScopeGuard([this] { m_zxEmulator->setPaused(false); });
    if (!flush(idx))
        return;
    m_zxEmulator->emulator().writeLock()->ejectDisk(std::size_t(idx));
    m_sources.remove(idx);
}

void Disks::setSource(int drive, const QString &name, const QString &path,
                      std::span<const uint8_t> bytes)
{
    const QUrl url(path);
    const auto local = url.isLocalFile() ? url.toLocalFile() : path;
    const auto sourcePath = StorageFiles::isDocument(local) || local.isEmpty()
            ? local
            : QFileInfo(local).canonicalFilePath();
    const std::string_view header(reinterpret_cast<const char *>(bytes.data()),
                                  std::min(bytes.size(), std::size_t{ 8 }));
    const bool dsk = header.starts_with("MV - CPC"sv) || header.starts_with("EXTENDED"sv);
    m_sources.insert(drive, { name, sourcePath, diskDigest(bytes), dsk });
}

void Disks::clearSources()
{
    m_sources.clear();
}

bool Disks::flush()
{
    const auto drives = m_zxEmulator->emulator().readLock()->diskDriveCount();
    bool saved = true;
    for (std::size_t drive = 0; drive < drives; ++drive)
        if (!flush(int(drive)))
            saved = false;
    return saved;
}

bool Disks::flush(int drive)
{
    std::optional<zxkit::DiskImage> snapshot;
    {
        auto emulator = m_zxEmulator->emulator().writeLock();
        const auto disk = emulator->diskDrive(std::size_t(drive));
        if (!disk || !disk->get().isModified())
            return true;
        snapshot = disk->get();
        // Later guest writes can mark the drive dirty while host I/O is in progress.
        disk->get().setModified(false);
    }

    QString error;
    try {
        auto source = m_sources.value(drive);
        if (!source.path.isEmpty() && !StorageFiles::isDocument(source.path)
            && QFileInfo(source.path).isWritable()) {
            auto bytes = source.dsk ? std::optional(snapshot->encodeExtendedDsk())
                                    : snapshot->encodeRaw();
            if (bytes) {
                const auto existing = StorageFiles::read(source.path, 32 * 1024 * 1024, error);
                if (error.isEmpty() && diskDigest(existing) == source.digest
                    && StorageFiles::write(source.path, *bytes, error)) {
                    m_sources[drive].digest = diskDigest(*bytes);
                    return true;
                }
            }
        }

        const auto bytes = snapshot->encodeExtendedDsk();
        const QDir saves(m_zxEmulator->savesPath());
        const auto base = QFileInfo(source.name).completeBaseName();
        QTemporaryFile copy(
                saves.filePath((base.isEmpty() ? u"Floppy"_s : base) + u"-XXXXXX.dsk"_s));
        if (!QDir().mkpath(saves.path())) {
            error = tr("Can't create '%1'.").arg(saves.path());
        } else if (copy.open()
                   && copy.write(reinterpret_cast<const char *>(bytes.data()), qint64(bytes.size()))
                           == qint64(bytes.size())
                   && copy.flush()) {
            const auto destination = copy.fileName();
            copy.setAutoRemove(false);
            setSource(drive, QFileInfo(destination).fileName(), destination, bytes);
            m_zxEmulator->showMessage(tr("Disk changes saved to '%1'.").arg(destination));
            return true;
        } else {
            error = copy.errorString();
        }
    } catch (const std::exception &e) {
        error = QString::fromUtf8(e.what());
    }

    {
        auto emulator = m_zxEmulator->emulator().writeLock();
        if (const auto disk = emulator->diskDrive(std::size_t(drive)))
            disk->get().setModified(true);
    }
    m_zxEmulator->showMessage(
            tr("Can't save changes to drive %1: %2").arg(QChar(u'A' + drive), error),
            ZxEmulator::Error);
    return false;
}
