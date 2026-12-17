#include "sys.h"
#include <QIcon>
#include <QQmlEngine>
#include <QQmlExtensionPlugin>

class OrionCorePlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override {
        qmlRegisterSingletonType<Sys>(uri, 1, 0, "Sys", [](QQmlEngine *, QJSEngine *) -> QObject * { return new Sys; });
    }
    void initializeEngine(QQmlEngine *engine, const char *) override {
        // Orion's own icons sit in the "Orion" theme, which inherits Papirus for everything else.
        QIcon::setThemeName("Orion");
        QIcon::setFallbackThemeName("Papirus");
        if (!engine->imageProvider("orion-icon")) engine->addImageProvider("orion-icon", new IconProvider);
    }
};

#include "plugin.moc"
