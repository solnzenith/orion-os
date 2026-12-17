#pragma once
#include <QFileSystemWatcher>
#include <QHash>
#include <QJSValue>
#include <QObject>
#include <QProcess>
#include <QQuickImageProvider>
#include <QTimer>
#include <QVariant>

// The one native object Orion's QML talks to: settings, processes and files.
class Sys : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap settings READ settings NOTIFY settingsChanged)
    Q_PROPERTY(QString home READ home CONSTANT)
    Q_PROPERTY(QString user READ user CONSTANT)
    Q_PROPERTY(QStringList args READ args CONSTANT)
    Q_PROPERTY(bool preview READ preview CONSTANT)
public:
    explicit Sys(QObject *parent = nullptr);

    QVariantMap settings() const { return m_settings; }
    QString home() const;
    QString user() const;
    QStringList args() const;
    bool preview() const { return false; }

    Q_INVOKABLE void setSetting(const QString &key, const QVariant &value);

    // run(): collect output, then callback(exitCode, stdout, stderr)
    Q_INVOKABLE void run(const QStringList &cmd, const QJSValue &done = QJSValue());
    // stream(): onLine(text) per line, then onDone(exitCode). Returns an id for send()/stop().
    Q_INVOKABLE int stream(const QStringList &cmd, const QJSValue &onLine, const QJSValue &onDone = QJSValue());
    Q_INVOKABLE void send(int id, const QString &text);
    Q_INVOKABLE void stop(int id);
    Q_INVOKABLE bool launch(const QStringList &cmd, const QString &cwd = QString());

    Q_INVOKABLE QString read(const QString &path) const;
    Q_INVOKABLE bool write(const QString &path, const QString &text);
    Q_INVOKABLE bool exists(const QString &path) const;
    Q_INVOKABLE bool mkdir(const QString &path);
    Q_INVOKABLE QVariantList list(const QString &dir, bool hidden = false) const;
    Q_INVOKABLE QVariantMap info(const QString &path) const;
    Q_INVOKABLE void copy(const QString &text);
    Q_INVOKABLE QString icon(const QString &name) const;
    Q_INVOKABLE QString fileUrl(const QString &path) const;
    Q_INVOKABLE QString localPath(const QString &urlOrPath) const;

signals:
    void settingsChanged();

private:
    void loadSettings();
    static void call(const QJSValue &fn, const QJSValueList &args);

    QString m_settingsPath;
    QVariantMap m_settings;
    QFileSystemWatcher m_watcher;
    QTimer m_reload;
    QHash<int, QProcess *> m_streams;
    int m_nextId = 1;
};

// image://orion-icon/<theme name or absolute path>
class IconProvider : public QQuickImageProvider {
public:
    IconProvider() : QQuickImageProvider(QQuickImageProvider::Pixmap) {}
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requested) override;
};
