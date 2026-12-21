/*
    Copyright (c) 2015-2026, BogDan Vatra <bogdan@kde.org>

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program. If not, see <http://www.gnu.org/licenses/>.
*/
#include "audiooutput.h"

#include <QAudioDevice>
#include <QAudioSink>
#include <QPointer>
#include <QThread>
#include <algorithm>
#include <array>

using namespace std::chrono_literals;

std::optional<std::chrono::milliseconds> AudioRecovery::next(std::chrono::milliseconds played)
{
    if (played >= 5s)
        attempts = 0;
    static constexpr std::array delays{ 0ms, 500ms, 2'000ms };
    if (attempts >= int(delays.size()))
        return std::nullopt;
    return delays[std::size_t(attempts++)];
}

AudioOutput::AudioOutput(const QAudioDevice &device, QObject *parent)
    : QObject(parent), m_device(device), m_control(std::make_shared<AudioBuffer::Control>())
{
    m_reopenTimer.setSingleShot(true);
    connect(&m_reopenTimer, &QTimer::timeout, this, &AudioOutput::reopen);
    connect(
            &m_devices, &QMediaDevices::audioOutputsChanged, this,
            [this] {
                if (m_running && m_device.isNull()
                    && (!m_sink || QMediaDevices::defaultAudioOutput().id() != m_activeDevice))
                    start();
            },
            Qt::QueuedConnection);
}

AudioOutput::~AudioOutput()
{
    stop();
}

void AudioOutput::start()
{
    Q_ASSERT(QThread::currentThread() == thread());
    m_running = true;
    m_recovery = {};
    m_reopenTimer.stop();
    reopen();
}

QString AudioOutput::open()
{
    Q_ASSERT(QThread::currentThread() == thread());
    close();
    const auto device = m_device.isNull() ? QMediaDevices::defaultAudioOutput() : m_device;
    if (device.isNull())
        return tr("No audio output device is available.");
    QAudioFormat format;
    // Float callbacks avoid an extra PCM copy on the common device path.
    for (const auto type : { QAudioFormat::Float, QAudioFormat::Int16 }) {
        for (const auto rate :
             { int(AudioBuffer::InputRate), device.preferredFormat().sampleRate() }) {
            for (const auto channels : { 2, 1 }) {
                format.setSampleFormat(type);
                format.setSampleRate(rate);
                format.setChannelCount(channels);
                if (device.isFormatSupported(format))
                    break;
            }
            if (device.isFormatSupported(format))
                break;
        }
        if (device.isFormatSupported(format))
            break;
    }
    if (!device.isFormatSupported(format))
        return tr("The audio output does not support PCM playback.");
    const auto buffer =
            std::make_shared<AudioBuffer>(format.sampleRate(), format.channelCount(), m_control);
    m_sink = std::make_unique<QAudioSink>(device, format);
    m_activeDevice = device.id();
#if QT_VERSION >= QT_VERSION_CHECK(6, 12, 0)
    m_sink->setNativePeriodFrameCount(512);
#endif
    // Let Qt finish processing a stop before recovery can destroy its sink.
    connect(
            m_sink.get(), &QAudioSink::stateChanged, this,
            [this, sink = QPointer(m_sink.get())](QtAudio::State state) {
                if (state != QtAudio::StoppedState || !sink || sink->state() != state)
                    return;
                const auto sinkError = sink->error();
                if (sinkError == QtAudio::NoError)
                    return;
                const auto error = tr("Audio playback failed (error %1).").arg(int(sinkError));
                if (sinkError == QtAudio::IOError)
                    recover(error, std::chrono::milliseconds(m_opened.elapsed()));
                else
                    emit errorOccurred(error);
            },
            Qt::QueuedConnection);
    publishBuffer(buffer);
    m_opened.start();
    if (format.sampleFormat() == QAudioFormat::Float) {
        m_sink->start([buffer](QSpan<float> output) {
            buffer->render({ output.data(), std::size_t(output.size()) });
        });
    } else {
        m_sink->start([buffer](QSpan<int16_t> output) {
            std::array<float, 1'024> temporary;
            for (qsizetype done = 0; done < output.size();) {
                const auto count = (std::min)(qsizetype(temporary.size()), output.size() - done);
                buffer->render(std::span(temporary).first(std::size_t(count)));
                for (qsizetype i = 0; i < count; ++i)
                    output[done + i] = int16_t(
                            std::clamp(temporary[std::size_t(i)] * 32768.0f, -32768.0f, 32767.0f));
                done += count;
            }
        });
    }
    if (m_sink->error() != QtAudio::NoError) {
        const auto error = tr("Can't start the audio output (error %1).").arg(int(m_sink->error()));
        close();
        return error;
    }
    return {};
}

void AudioOutput::stop()
{
    Q_ASSERT(QThread::currentThread() == thread());
    m_running = false;
    m_reopenTimer.stop();
    close();
}

void AudioOutput::close()
{
    publishBuffer({});
    // Destroying the sink joins/releases its callback before releasing the queue.
    m_sink.reset();
}

void AudioOutput::reopen()
{
    if (const auto error = open(); !error.isEmpty())
        recover(error, 0ms);
}

void AudioOutput::recover(const QString &error, std::chrono::milliseconds played)
{
    if (const auto delay = m_recovery.next(played)) {
        m_reopenTimer.start(*delay);
        return;
    }
    // Without a sink, the next change to the outputs tries again.
    close();
    emit errorOccurred(error);
}

void AudioOutput::write(std::span<const int16_t> samples, uint32_t rate, uint8_t channels,
                        uint32_t speedPercent)
{
    if (rate != AudioBuffer::InputRate || channels != 2)
        return;
    if (const auto stream = buffer())
        stream->push(samples, speedPercent);
}

AudioBuffer::Statistics AudioOutput::statistics() const
{
    if (const auto stream = buffer())
        return stream->statistics();
    return {};
}

std::shared_ptr<AudioBuffer> AudioOutput::buffer() const
{
    const std::lock_guard lock(m_bufferMutex);
    return m_buffer;
}

void AudioOutput::publishBuffer(std::shared_ptr<AudioBuffer> next)
{
    {
        const std::lock_guard lock(m_bufferMutex);
        m_buffer.swap(next);
    }
    // The retired queue is released outside the short publication lock.
}
