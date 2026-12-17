// orion-app <name> [args...]  ->  runs /usr/share/orion/apps/<name>/Main.qml
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <cstdio>

int main(int argc, char **argv) {
    if (qEnvironmentVariableIsEmpty("QT_NO_XDG_DESKTOP_PORTAL")) qputenv("QT_NO_XDG_DESKTOP_PORTAL", "1");   // Orion's own apps have no use for those helper programs
    if (argc < 2) {
        std::fprintf(stderr, "usage: orion-app <name> [args...]\n");
        return 2;
    }
    // One render thread less per window, and no disk cache misses on a read-only /usr.
    if (qEnvironmentVariableIsEmpty("QSG_RENDER_LOOP")) qputenv("QSG_RENDER_LOOP", "basic");

    QGuiApplication app(argc, argv);
    const QString name = QString::fromLocal8Bit(argv[1]);
    const QString root = qEnvironmentVariable("ORION_APPS", "/usr/share/orion/apps");
    const QString qml = QString("%1/%2/Main.qml").arg(root, name);
    if (name.contains('/') || !QFile::exists(qml)) {
        std::fprintf(stderr, "orion-app: no app called '%s'\n", argv[1]);
        return 2;
    }
    app.setOrganizationName("orion");
    app.setApplicationName("orion-" + name);
    app.setDesktopFileName("orion-" + name);
    app.setProperty("orionArgs", app.arguments().mid(2));

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl::fromLocalFile(qml));
    return app.exec();
}
