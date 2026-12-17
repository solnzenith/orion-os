#include "sys.h"
#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMimeDatabase>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUrl>

static const char *kDefaults = "/usr/share/orion/defaults.json";

Sys::Sys(QObject *parent) : QObject(parent) {
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/orion";
    QDir().mkpath(dir);
    m_settingsPath = dir + "/settings.json";
    loadSettings();

    // Watch the directory too: atomic saves replace the file and drop a plain file watch.
    m_watcher.addPath(dir);
    if (QFile::exists(m_settingsPath)) m_watcher.addPath(m_settingsPath);
    m_reload.setSingleShot(true);
    m_reload.setInterval(40);
    connect(&m_reload, &QTimer::timeout, this, [this] {
        if (QFile::exists(m_settingsPath) && !m_watcher.files().contains(m_settingsPath))
            m_watcher.addPath(m_settingsPath);
        const QVariantMap before = m_settings;
        loadSettings();
        if (before != m_settings) emit settingsChanged();
    });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_reload.start(); });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_reload.start(); });
}

static QVariantMap readJson(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return {};
    return QJsonDocument::fromJson(f.readAll()).object().toVariantMap();
}

void Sys::loadSettings() {
    QVariantMap merged = readJson(kDefaults);
    merged.insert(readJson(m_settingsPath));
    m_settings = merged;
}

void Sys::setSetting(const QString &key, const QVariant &value) {
    QVariant v = value;
    if (v.userType() == qMetaTypeId<QJSValue>()) v = v.value<QJSValue>().toVariant();
    QVariantMap mine = readJson(m_settingsPath);
    if (m_settings.value(key) == v && mine.contains(key)) return;
    mine.insert(key, v);
    QSaveFile f(m_settingsPath);
    if (f.open(QIODevice::WriteOnly)) {
        f.write(QJsonDocument(QJsonObject::fromVariantMap(mine)).toJson());
        f.commit();
    }
    m_settings.insert(key, v);
    emit settingsChanged();
}

QString Sys::home() const { return QDir::homePath(); }
QString Sys::user() const { return qEnvironmentVariable("USER"); }

QStringList Sys::args() const {
    const QVariant v = qApp ? qApp->property("orionArgs") : QVariant();
    return v.toStringList();
}

void Sys::call(const QJSValue &fn, const QJSValueList &args) {
    if (!fn.isCallable()) return;
    QJSValue f = fn;
    const QJSValue r = f.call(args);
    if (r.isError())
        qWarning("orion callback: %s (%s:%d)", qPrintable(r.toString()),
                 qPrintable(r.property("fileName").toString()), r.property("lineNumber").toInt());
}

void Sys::run(const QStringList &cmd, const QJSValue &done) {
    if (cmd.isEmpty()) return;
    auto *p = new QProcess(this);
    p->setProgram(cmd.first());
    p->setArguments(cmd.mid(1));
    connect(p, &QProcess::finished, this, [p, done](int code, QProcess::ExitStatus st) {
        call(done, {QJSValue(st == QProcess::NormalExit ? code : 255),
                    QJSValue(QString::fromUtf8(p->readAllStandardOutput())),
                    QJSValue(QString::fromUtf8(p->readAllStandardError()))});
        p->deleteLater();
    });
    connect(p, &QProcess::errorOccurred, this, [p, done](QProcess::ProcessError e) {
        if (e != QProcess::FailedToStart) return;
        call(done, {QJSValue(127), QJSValue(QString()), QJSValue(p->errorString())});
        p->deleteLater();
    });
    p->start();
    p->closeWriteChannel();
}

int Sys::stream(const QStringList &cmd, const QJSValue &onLine, const QJSValue &onDone) {
    if (cmd.isEmpty()) return 0;
    const int id = m_nextId++;
    auto *p = new QProcess(this);
    m_streams.insert(id, p);
    p->setProcessChannelMode(QProcess::MergedChannels);
    p->setProgram(cmd.first());
    p->setArguments(cmd.mid(1));
    // Progress bars redraw with \r, so treat it as a line end as well.
    auto drain = [p, onLine](bool all) {
        QByteArray buf = p->property("buf").toByteArray() + p->readAllStandardOutput();
        buf.replace('\r', '\n');
        int nl;
        while ((nl = buf.indexOf('\n')) >= 0) {
            const QString line = QString::fromUtf8(buf.left(nl));
            buf.remove(0, nl + 1);
            if (!line.trimmed().isEmpty()) call(onLine, {QJSValue(line)});
        }
        if (all && !buf.trimmed().isEmpty()) {
            call(onLine, {QJSValue(QString::fromUtf8(buf))});
            buf.clear();
        }
        p->setProperty("buf", buf);
    };
    connect(p, &QProcess::readyReadStandardOutput, this, [drain] { drain(false); });
    connect(p, &QProcess::finished, this, [this, p, id, drain, onDone](int code, QProcess::ExitStatus st) {
        drain(true);
        m_streams.remove(id);
        call(onDone, {QJSValue(st == QProcess::NormalExit ? code : 255)});
        p->deleteLater();
    });
    connect(p, &QProcess::errorOccurred, this, [this, p, id, onLine, onDone](QProcess::ProcessError e) {
        if (e != QProcess::FailedToStart) return;
        m_streams.remove(id);
        call(onLine, {QJSValue(p->errorString())});
        call(onDone, {QJSValue(127)});
        p->deleteLater();
    });
    p->start();
    return id;
}

void Sys::send(int id, const QString &text) {
    if (auto *p = m_streams.value(id)) p->write(text.toUtf8());
}

void Sys::stop(int id) {
    if (auto *p = m_streams.value(id)) p->terminate();
}

bool Sys::launch(const QStringList &cmd, const QString &cwd) {
    if (cmd.isEmpty()) return false;
    QProcess p;
    p.setProgram(cmd.first());
    p.setArguments(cmd.mid(1));
    p.setWorkingDirectory(cwd.isEmpty() ? QDir::homePath() : cwd);
    p.setStandardOutputFile(QProcess::nullDevice());
    p.setStandardErrorFile(QProcess::nullDevice());
    return p.startDetached();
}

QString Sys::read(const QString &path) const {
    QFile f(localPath(path));
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

bool Sys::write(const QString &path, const QString &text) {
    QSaveFile f(localPath(path));
    if (!f.open(QIODevice::WriteOnly)) return false;
    f.write(text.toUtf8());
    return f.commit();
}

bool Sys::exists(const QString &path) const { return QFileInfo::exists(localPath(path)); }
bool Sys::mkdir(const QString &path) { return QDir().mkpath(localPath(path)); }

static QVariantMap describe(const QFileInfo &fi) {
    static QMimeDatabase db;
    const QMimeType mt = db.mimeTypeForFile(fi, QMimeDatabase::MatchExtension);
    return {{"name", fi.fileName()},
            {"path", fi.absoluteFilePath()},
            {"parent", fi.absolutePath()},
            {"dir", fi.isDir()},
            {"link", fi.isSymLink()},
            {"size", double(fi.size())},
            {"modified", fi.lastModified()},
            {"writable", fi.isWritable()},
            {"mime", fi.isDir() ? QStringLiteral("inode/directory") : mt.name()},
            {"kind", fi.isDir() ? QStringLiteral("Folder") : mt.comment()},
            {"icon", fi.isDir() ? QStringLiteral("folder") : mt.iconName()}};
}

QVariantList Sys::list(const QString &dir, bool hidden) const {
    QDir d(localPath(dir));
    QDir::Filters f = QDir::AllEntries | QDir::NoDotAndDotDot | QDir::System;
    if (hidden) f |= QDir::Hidden;
    QVariantList out;
    const auto entries = d.entryInfoList(f, QDir::DirsFirst | QDir::Name | QDir::IgnoreCase | QDir::LocaleAware);
    out.reserve(entries.size());
    for (const QFileInfo &fi : entries) out.append(describe(fi));
    return out;
}

QVariantMap Sys::info(const QString &path) const { return describe(QFileInfo(localPath(path))); }

void Sys::copy(const QString &text) {
    if (auto *c = QGuiApplication::clipboard()) c->setText(text);
}

QString Sys::icon(const QString &name) const {
    return "image://orion-icon/" + QString::fromLatin1(QUrl::toPercentEncoding(name.isEmpty() ? "application-x-executable" : name));
}

QString Sys::fileUrl(const QString &path) const {
    return path.contains("://") ? path : QString::fromLatin1(QUrl::fromLocalFile(path).toEncoded());
}

QString Sys::localPath(const QString &p) const {
    if (p.startsWith("file://")) return QUrl(p).toLocalFile();
    if (p == "~" || p.startsWith("~/")) return QDir::homePath() + p.mid(1);
    return p;
}

QPixmap IconProvider::requestPixmap(const QString &rawId, QSize *size, const QSize &requested) {
    const QString id = QUrl::fromPercentEncoding(rawId.toUtf8());
    const int side = qMax(16, qMax(requested.width(), requested.height()) > 0 ? qMax(requested.width(), requested.height()) : 64);
    QIcon icon;
    if (id.startsWith('/')) {
        icon = QIcon(id);
    } else {
        icon = QIcon::fromTheme(id);
        if (icon.isNull()) {
            for (const char *ext : {"png", "svg", "xpm"}) {
                const QString p = QString("/usr/share/pixmaps/%1.%2").arg(id, ext);
                if (QFile::exists(p)) { icon = QIcon(p); break; }
            }
        }
    }
    if (icon.isNull()) icon = QIcon::fromTheme("application-x-executable");
    QPixmap pm = icon.pixmap(QSize(side, side), 1.0);
    if (pm.isNull()) { pm = QPixmap(side, side); pm.fill(Qt::transparent); }
    if (size) *size = pm.size();
    return pm;
}
