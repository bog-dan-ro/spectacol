/*
    Copyright (c) 2015-2026, BogDan Vatra <bogdan@kde.org>

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <http://www.gnu.org/licenses/>.
*/

#include "androidintegration.h"
#include "contenturi.h"
#include "zxemulator.h"

#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QFuture>
#include <QGuiApplication>
#include <QInputMethod>
#include <QJniArray>
#include <QJniEnvironment>
#include <QJniObject>
#include <QKeyEvent>
#include <QMetaObject>
#include <QPointer>
#include <QWindow>
#include <QtCore/private/qandroidextras_p.h>
#include <QtCore/private/qjnihelpers_p.h>

#include <unistd.h>

using namespace Qt::StringLiterals;
namespace AndroidIntegration {
namespace {
// android.content.Intent and android.app.Activity constants
constexpr jint grantRead = 0x1;
constexpr jint grantWrite = 0x2;
constexpr jint resultOk = -1;
constexpr int pickFolderRequest = 0x5350;
constexpr jint matchDefaultOnly = 0x00010000;

QJniObject context()
{
    return QJniObject(QNativeInterface::QAndroidApplication::context());
}

QJniObject contentResolver()
{
    return context().callObjectMethod("getContentResolver", "()Landroid/content/ContentResolver;");
}

QJniObject parseUri(const QString &uri)
{
    // Android grants access to the encoded URI. QML's URL strings can have
    // literal spaces, including the suffix added to duplicate export names.
    const auto encoded = QUrl(uri).toString(QUrl::FullyEncoded);
    return QJniObject::callStaticObjectMethod("android/net/Uri", "parse",
                                              "(Ljava/lang/String;)Landroid/net/Uri;",
                                              QJniObject::fromString(encoded).object<jstring>());
}

QJniObject folderIntent()
{
    return QJniObject("android/content/Intent", "(Ljava/lang/String;)V",
                      QJniObject::fromString(u"android.intent.action.OPEN_DOCUMENT_TREE"_s)
                              .object<jstring>());
}

QJniObject folderPickerIntent()
{
    const auto manager = context().callObjectMethod("getPackageManager",
                                                    "()Landroid/content/pm/PackageManager;");
    auto intent = folderIntent();
    // Needs the manifest's <queries> entry for OPEN_DOCUMENT_TREE.
    const auto activities = manager.callObjectMethod("queryIntentActivities",
                                                     "(Landroid/content/Intent;I)Ljava/util/List;",
                                                     intent.object(), matchDefaultOnly);
    // Android TV's framework stub resolves the intent but closes without picking a folder.
    const auto tvStub = u"com.android.tv.frameworkpackagestubs"_s;
    bool hasStub = false;
    QJniObject pickerPackage;
    const auto count = activities.callMethod<jint>("size");
    for (jint i = 0; i < count; ++i) {
        const auto info = activities.callObjectMethod("get", "(I)Ljava/lang/Object;", i);
        const auto activity =
                info.getObjectField("activityInfo", "Landroid/content/pm/ActivityInfo;");
        const auto package = activity.getObjectField<jstring>("packageName");
        if (package.toString() == tvStub)
            hasStub = true;
        else if (!pickerPackage.isValid())
            pickerPackage = package;
    }
    if (!pickerPackage.isValid())
        return {};
    if (!hasStub)
        return intent;
    return intent.callObjectMethod("setPackage", "(Ljava/lang/String;)Landroid/content/Intent;",
                                   pickerPackage.object<jstring>());
}

// The UriPermission entries Android keeps for us
template <typename Fn> void forEachGrant(Fn &&fn)
{
    const auto list =
            contentResolver().callObjectMethod("getPersistedUriPermissions", "()Ljava/util/List;");
    if (!list.isValid())
        return;
    const auto count = list.callMethod<jint>("size");
    for (jint i = 0; i < count; ++i) {
        const auto grant = list.callObjectMethod("get", "(I)Ljava/lang/Object;", i);
        const auto uri = grant.callObjectMethod("getUri", "()Landroid/net/Uri;");
        jint flags = 0;
        if (grant.callMethod<jboolean>("isReadPermission"))
            flags |= grantRead;
        if (grant.callMethod<jboolean>("isWritePermission"))
            flags |= grantWrite;
        fn(uri, uri.toString(), flags);
    }
}
class IntentHandler final : public QObject, public QtAndroidPrivate::NewIntentListener
{
public:
    explicit IntentHandler(QObject *parent) : QObject(parent)
    {
        QtAndroidPrivate::registerNewIntentListener(this);
        handle(QJniObject(QNativeInterface::QAndroidApplication::context())
                       .callObjectMethod("getIntent", "()Landroid/content/Intent;"));
    }
    ~IntentHandler() override
    {
        QtAndroidPrivate::unregisterNewIntentListener(this);
    }
    bool handleNewIntent(JNIEnv *, jobject intent) override
    {
        return handle(QJniObject(intent));
    }

private:
    bool handle(const QJniObject &intent)
    {
        if (!intent.isValid()
            || intent.callObjectMethod("getAction", "()Ljava/lang/String;").toString()
                    != u"android.intent.action.VIEW"_s)
            return false;
        const QUrl url(intent.callObjectMethod("getDataString", "()Ljava/lang/String;").toString());
        if (url.scheme() != u"content"_s && !url.isLocalFile())
            return false;
        // Android delivers new intents on its Java UI thread, not Qt's GUI thread.
        QMetaObject::invokeMethod(
                this, [url] { ZxEmulator::instance().openExternalFile(url); },
                Qt::QueuedConnection);
        return true;
    }
};

class TextInputNavigation final : public QObject
{
public:
    explicit TextInputNavigation(QObject *parent) : QObject(parent)
    {
        qGuiApp->installEventFilter(this);
        connect(qGuiApp, &QGuiApplication::focusObjectChanged, this, [] {
            if (auto *window = QGuiApplication::focusWindow();
                window && QInputMethod::queryFocusObject(Qt::ImEnabled, {}).toBool())
                prepareEditor(window);
        });
    }

protected:
    bool eventFilter(QObject *object, QEvent *event) override
    {
        auto *window = QGuiApplication::focusWindow();
        if (object != window
            || (event->type() != QEvent::KeyPress && event->type() != QEvent::KeyRelease))
            return false;

        // Android's D-pad centre and GamepadLegacy's generated Return activate the editor.
        const auto *keyEvent = static_cast<QKeyEvent *>(event);
        const bool activatesEditor = keyEvent->key() == Qt::Key_Enter
                || (keyEvent->key() == Qt::Key_Return && !keyEvent->spontaneous());
        if (!activatesEditor || !keyEvent->text().isEmpty()
            || !QInputMethod::queryFocusObject(Qt::ImEnabled, {}).toBool())
            return false;

        // Wait for release so the key that opens the IME can't also select a key in it.
        auto *inputMethod = QGuiApplication::inputMethod();
        if (event->type() == QEvent::KeyRelease && !keyEvent->isAutoRepeat()
            && !inputMethod->isVisible())
            showKeyboard(window);
        return true;
    }

private:
    void showKeyboard(QWindow *window)
    {
        const QPointer focusObject(QGuiApplication::focusObject());
        prepareEditor(window).then(this, [focusObject] {
            if (focusObject && focusObject == QGuiApplication::focusObject())
                QGuiApplication::inputMethod()->show();
        });
    }

    static QFuture<void> prepareEditor(QWindow *window)
    {
        const QJniObject view(reinterpret_cast<jobject>(window->winId()));
        // Qt enables its native editor on the first touch. Remote and gamepad users may never tap.
        return QNativeInterface::QAndroidApplication::runOnAndroidMainThread([view] {
            const auto editor =
                    view.getObjectField("m_editText", "Lorg/qtproject/qt/android/QtEditText;");
            if (editor.isValid() && !editor.callMethod<jboolean>("isFocusableInTouchMode")) {
                editor.callMethod<void>("setFocusableInTouchMode", true);
                view.callMethod<void>("updateFocusedEditText");
                editor.callMethod<jboolean>("requestFocus");
            }
        });
    }
};
} // namespace
void install(QObject *parent)
{
    new IntentHandler(parent);
    new TextInputNavigation(parent);
}

QString displayName(const QUrl &url)
{
    if (url.scheme() != u"content"_s)
        return QFileInfo(url.isLocalFile() ? url.toLocalFile() : url.toString()).fileName();
    const auto uri = parseUri(url.toString(QUrl::FullyEncoded));
    const auto columns = QJniArray<jstring>::fromContainer(QStringList{ u"_display_name"_s });
    auto cursor = contentResolver().callObjectMethod(
            "query",
            "(Landroid/net/Uri;[Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;Ljava/lang/"
            "String;)Landroid/database/Cursor;",
            uri.object(), columns.object<jobjectArray>(), nullptr, nullptr, nullptr);
    QString name;
    if (cursor.isValid()) {
        const auto columnName = QJniObject::fromString(u"_display_name"_s);
        const auto column = cursor.callMethod<jint>("getColumnIndex", "(Ljava/lang/String;)I",
                                                    columnName.object<jstring>());
        if (column >= 0 && cursor.callMethod<jboolean>("moveToFirst"))
            name = cursor.callObjectMethod("getString", "(I)Ljava/lang/String;", column).toString();
        cursor.callMethod<void>("close");
    }
    return name.isEmpty() ? QFileInfo(url.path()).fileName() : name;
}

bool openDocument(const QUrl &url, QFile &file)
{
    if (url.isLocalFile() || url.scheme() != u"content"_s) {
        file.setFileName(url.isLocalFile() ? url.toLocalFile() : url.toString());
        return file.open(QIODevice::ReadOnly);
    }
    // The URI exactly as Android sent it: its grant is for that string
    const auto descriptor = contentResolver().callObjectMethod(
            "openFileDescriptor",
            "(Landroid/net/Uri;Ljava/lang/String;)Landroid/os/ParcelFileDescriptor;",
            parseUri(url.toString(QUrl::FullyEncoded)).object(),
            QJniObject::fromString(u"r"_s).object<jstring>());
    QJniEnvironment env;
    if (!env.checkAndClearExceptions(QJniEnvironment::OutputMode::Verbose)
        && descriptor.isValid()) {
        const int fd = descriptor.callMethod<jint>("detachFd");
        if (fd >= 0) {
            if (file.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle))
                return true;
            ::close(fd);
        }
    }
    // Qt's own content engine handles the providers it knows
    file.setFileName(url.toString());
    return file.open(QIODevice::ReadOnly);
}

std::vector<Document> listFolder(const QString &folder)
{
    const auto uri = parseUri(ContentUri::canonical(folder));
    const auto parentId = QJniObject::callStaticObjectMethod(
            "android/provider/DocumentsContract", "getDocumentId",
            "(Landroid/net/Uri;)Ljava/lang/String;", uri.object());
    const auto children = QJniObject::callStaticObjectMethod(
            "android/provider/DocumentsContract", "buildChildDocumentsUriUsingTree",
            "(Landroid/net/Uri;Ljava/lang/String;)Landroid/net/Uri;", uri.object(),
            parentId.object<jstring>());
    const auto columns = QJniArray<jstring>::fromContainer(QStringList{
            u"document_id"_s, u"_display_name"_s, u"mime_type"_s, u"last_modified"_s, u"_size"_s });
    const auto cursor = contentResolver().callObjectMethod(
            "query",
            "(Landroid/net/Uri;[Ljava/lang/String;Ljava/lang/String;[Ljava/lang/String;Ljava/lang/"
            "String;)Landroid/database/Cursor;",
            children.object(), columns.object<jobjectArray>(), nullptr, nullptr, nullptr);
    QJniEnvironment env;
    if (env.checkAndClearExceptions(QJniEnvironment::OutputMode::Verbose) || !cursor.isValid())
        return {};

    std::vector<Document> documents;
    const auto column = [&](const QString &name) {
        return cursor.callMethod<jint>("getColumnIndex", "(Ljava/lang/String;)I",
                                       QJniObject::fromString(name).object<jstring>());
    };
    const auto idColumn = column(u"document_id"_s);
    const auto nameColumn = column(u"_display_name"_s);
    const auto typeColumn = column(u"mime_type"_s);
    const auto modifiedColumn = column(u"last_modified"_s);
    const auto sizeColumn = column(u"_size"_s);
    if (idColumn >= 0 && nameColumn >= 0 && typeColumn >= 0) {
        while (cursor.callMethod<jboolean>("moveToNext")) {
            const auto id = cursor.callObjectMethod("getString", "(I)Ljava/lang/String;", idColumn);
            const auto name =
                    cursor.callObjectMethod("getString", "(I)Ljava/lang/String;", nameColumn)
                            .toString();
            const auto type =
                    cursor.callObjectMethod("getString", "(I)Ljava/lang/String;", typeColumn)
                            .toString();
            const auto document = QJniObject::callStaticObjectMethod(
                    "android/provider/DocumentsContract", "buildDocumentUriUsingTree",
                    "(Landroid/net/Uri;Ljava/lang/String;)Landroid/net/Uri;", uri.object(),
                    id.object<jstring>());
            QDateTime modified;
            if (modifiedColumn >= 0
                && !cursor.callMethod<jboolean>("isNull", "(I)Z", modifiedColumn))
                modified = QDateTime::fromMSecsSinceEpoch(
                        cursor.callMethod<jlong>("getLong", "(I)J", modifiedColumn));
            qint64 size = 0;
            if (sizeColumn >= 0 && !cursor.callMethod<jboolean>("isNull", "(I)Z", sizeColumn))
                size = cursor.callMethod<jlong>("getLong", "(I)J", sizeColumn);
            documents.push_back({ name, document.toString(), modified,
                                  type == u"vnd.android.document/directory"_s, size });
        }
    }
    cursor.callMethod<void>("close");
    if (env.checkAndClearExceptions(QJniEnvironment::OutputMode::Verbose))
        return {};
    return documents;
}

bool openDocumentForWriting(const QString &uri, QFile &file)
{
    const auto open = [&](const QString &mode) {
        auto descriptor = contentResolver().callObjectMethod(
                "openFileDescriptor",
                "(Landroid/net/Uri;Ljava/lang/String;)Landroid/os/ParcelFileDescriptor;",
                parseUri(uri).object(), QJniObject::fromString(mode).object<jstring>());
        QJniEnvironment env;
        if (env.checkAndClearExceptions(QJniEnvironment::OutputMode::Verbose)
            || !descriptor.isValid())
            return -1;
        return int(descriptor.callMethod<jint>("detachFd"));
    };
    // Truncating ("wt") isn't supported by every provider: then write ("w") and cut the rest
    int fd = open(u"wt"_s);
    if (fd < 0)
        fd = open(u"w"_s);
    if (fd < 0)
        return false;
    if (!file.open(fd, QIODevice::WriteOnly, QFileDevice::AutoCloseHandle)) {
        ::close(fd);
        return false;
    }
    return true;
}

bool writeDocument(const QString &uri, std::span<const uint8_t> bytes)
{
    QFile file;
    if (!openDocumentForWriting(uri, file))
        return false;
    const auto size = qint64(bytes.size());
    return file.write(reinterpret_cast<const char *>(bytes.data()), size) == size
            && file.resize(size) && file.flush();
}

QString createDocument(const QString &folder, const QString &mimeType, const QString &name)
{
    const auto document = QJniObject::callStaticObjectMethod(
            "android/provider/DocumentsContract", "createDocument",
            "(Landroid/content/ContentResolver;Landroid/net/Uri;Ljava/lang/String;Ljava/lang/"
            "String;)Landroid/net/Uri;",
            contentResolver().object(), parseUri(ContentUri::canonical(folder)).object(),
            QJniObject::fromString(mimeType).object<jstring>(),
            QJniObject::fromString(name).object<jstring>());
    QJniEnvironment env;
    if (env.checkAndClearExceptions(QJniEnvironment::OutputMode::Verbose) || !document.isValid())
        return {};
    return ContentUri::canonical(document.toString());
}

QString renameDocument(const QString &uri, const QString &name)
{
    const auto document = QJniObject::callStaticObjectMethod(
            "android/provider/DocumentsContract", "renameDocument",
            "(Landroid/content/ContentResolver;Landroid/net/Uri;Ljava/lang/String;)Landroid/net/"
            "Uri;",
            contentResolver().object(), parseUri(ContentUri::canonical(uri)).object(),
            QJniObject::fromString(name).object<jstring>());
    QJniEnvironment env;
    if (env.checkAndClearExceptions(QJniEnvironment::OutputMode::Verbose) || !document.isValid())
        return {};
    return ContentUri::canonical(document.toString());
}

bool deleteDocument(const QString &uri)
{
    const bool deleted = QJniObject::callStaticMethod<jboolean>(
            "android/provider/DocumentsContract", "deleteDocument",
            "(Landroid/content/ContentResolver;Landroid/net/Uri;)Z", contentResolver().object(),
            parseUri(ContentUri::canonical(uri)).object());
    QJniEnvironment env;
    return !env.checkAndClearExceptions(QJniEnvironment::OutputMode::Verbose) && deleted;
}

bool canPickFolders()
{
    return folderPickerIntent().isValid();
}

bool pickFolder(const QString &initialDocument, std::function<void(const QString &tree)> done)
{
    auto intent = folderPickerIntent();
    if (!intent.isValid())
        return false;
    if (!initialDocument.isEmpty()) {
        const auto extra = QJniObject::fromString(u"android.provider.extra.INITIAL_URI"_s);
        intent.callObjectMethod(
                "putExtra", "(Ljava/lang/String;Landroid/os/Parcelable;)Landroid/content/Intent;",
                extra.object<jstring>(), parseUri(initialDocument).object());
    }
    QtAndroidPrivate::startActivity(
            intent, pickFolderRequest,
            [done = std::move(done)](int, int resultCode, const QJniObject &data) {
                // Android's UI thread: keep the grant while the result's flags are at hand
                QString tree;
                const auto uri = resultCode == resultOk && data.isValid()
                        ? data.callObjectMethod("getData", "()Landroid/net/Uri;")
                        : QJniObject();
                if (uri.isValid()) {
                    const jint flags = data.callMethod<jint>("getFlags") & (grantRead | grantWrite);
                    contentResolver().callMethod<void>("takePersistableUriPermission",
                                                       "(Landroid/net/Uri;I)V", uri.object(),
                                                       flags);
                    QJniEnvironment env;
                    if (env.checkAndClearExceptions())
                        qWarning() << "Android didn't keep the access to" << uri.toString();
                    tree = uri.toString();
                }
                QMetaObject::invokeMethod(qApp, [done, tree] { done(tree); }, Qt::QueuedConnection);
            });
    return true;
}

void releaseFolder(const QString &tree)
{
    const auto root = ContentUri::canonical(tree);
    forEachGrant([&](const QJniObject &uri, const QString &text, jint flags) {
        if (ContentUri::canonical(text) != root || !flags)
            return;
        contentResolver().callMethod<void>("releasePersistableUriPermission",
                                           "(Landroid/net/Uri;I)V", uri.object(), flags);
        QJniEnvironment env;
        env.checkAndClearExceptions();
    });
}

QStringList grantedFolders()
{
    QStringList folders;
    forEachGrant([&](const QJniObject &, const QString &text, jint flags) {
        if (flags & grantRead)
            folders.append(text);
    });
    return folders;
}
} // namespace AndroidIntegration
