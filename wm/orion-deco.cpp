// Title bars for windows that don't draw their own: Windows apps, Android apps, the terminal.
// They match qml/Orion/Ui/AppWindow.qml. Grown from Wayfire 0.9's "decoration" plugin,
// Copyright (c) 2018 Ilia Bozhinov and the Wayfire contributors, MIT licence.
#include <cairo.h>
#include <cmath>
#include <linux/input-event-codes.h>
#include <pango/pangocairo.h>
#include <wayfire/core.hpp>
#include <wayfire/matcher.hpp>
#include <wayfire/nonstd/wlroots-full.hpp>
#include <wayfire/opengl.hpp>
#include <wayfire/output.hpp>
#include <wayfire/plugin.hpp>
#include <wayfire/plugins/common/cairo-util.hpp>
#include <wayfire/plugins/common/simple-texture.hpp>
#include <wayfire/scene-input.hpp>
#include <wayfire/scene-operations.hpp>
#include <wayfire/scene-render.hpp>
#include <wayfire/signal-definitions.hpp>
#include <wayfire/toplevel-view.hpp>
#include <wayfire/toplevel.hpp>
#include <wayfire/txn/transaction-manager.hpp>
#include <wayfire/view.hpp>
#include <wayfire/window-manager.hpp>
#include <wayfire/workarea.hpp>

namespace
{
constexpr int GRIP = 6;        // invisible edge outside the window, wide enough to grab
constexpr int CORNER = 16;
constexpr int BTN = 14, GAP = 8, FIRST = 14;   // same sizes as AppWindow.qml
constexpr double RADIUS = 11;

wf::decoration_margins_t margins_for(const wf::toplevel_state_t& state, int title)
{
    if (state.fullscreen) return {0, 0, 0, 0};
    const int g = state.tiled_edges ? 0 : GRIP;
    return wf::decoration_margins_t{.left = g, .right = g, .bottom = g, .top = title + g};
}

void paint(cairo_t *c, wf::color_t k, double a = 1) { cairo_set_source_rgba(c, k.r, k.g, k.b, k.a * a); }
}

class orion_deco_node_t : public wf::scene::node_t, public wf::pointer_interaction_t, public wf::touch_interaction_t
{
    std::weak_ptr<wf::toplevel_view_interface_t> _view;
    wf::simple_texture_t bar;
    std::string drawn;                    // what the bar texture shows now
    int hovered = -1, pressed = -1;       // 0 close, 1 minimise, 2 maximise
    bool over_buttons = false, grabbed = false;
    uint32_t last_press = 0;
    wf::point_t at{-1, -1};
    const bool dialog;

    wf::option_wrapper_t<wf::color_t> active_color{"orion-deco/active_color"}, inactive_color{"orion-deco/inactive_color"};
    wf::option_wrapper_t<wf::color_t> text_color{"orion-deco/text_color"}, faint_color{"orion-deco/faint_color"}, edge_color{"orion-deco/edge_color"}, button_color{"orion-deco/button_color"};
    wf::option_wrapper_t<std::string> font{"orion-deco/font"};
    wf::signal::connection_t<wf::view_title_changed_signal> on_title = [=] (auto) { redraw(); };

  public:
    wf::option_wrapper_t<int> title_height{"orion-deco/title_height"};
    wf::dimensions_t size{0, 0};
    wf::decoration_margins_t m{0, 0, 0, 0};

    orion_deco_node_t(wayfire_toplevel_view view) : node_t(false), dialog(view->parent != nullptr)
    {
        _view = view->weak_from_this();
        view->connect(&on_title);
    }

    wf::point_t offset() const { return {-m.left, -m.top}; }
    wf::geometry_t get_bounding_box() override { return wf::construct_box(offset(), size); }
    void redraw() { wf::scene::damage_node(shared_from_this(), get_bounding_box()); }

    void sync(wf::dimensions_t dims, const wf::toplevel_state_t& state)
    {
        redraw();
        size = dims;
        m = margins_for(state, title_height);
        redraw();
    }

    // ── Drawing ─────────────────────────────────────────────────────────────
    int line() const { return m.left ? 1 : 0; }   // hairline around a floating window

    void draw_bar(int w, int h, double scale, bool active, const std::string& title)
    {
        const std::string key = std::to_string(w) + "/" + std::to_string(h) + "/" + std::to_string(scale) + "/" + std::to_string(active) + std::to_string(over_buttons) +
            std::to_string(hovered) + std::to_string(pressed) + std::to_string(line()) + ((wf::color_t)active_color == (wf::color_t)inactive_color ? "=" : "!") +
            std::to_string(((wf::color_t)active_color).r) + title;
        if (key == drawn) return;
        drawn = key;

        auto surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, std::max(1, int(std::lround(w * scale))), std::max(1, int(std::lround(h * scale))));
        auto c = cairo_create(surface);
        cairo_scale(c, scale, scale);

        const double r = line() ? RADIUS : 0, i = line() / 2.0;
        auto outline = [&]
        {
            cairo_new_path(c);
            cairo_move_to(c, i, h);
            if (r > 0)
            {
                cairo_arc(c, i + r, i + r, r, M_PI, 1.5 * M_PI);
                cairo_arc(c, w - i - r, i + r, r, 1.5 * M_PI, 2 * M_PI);
            } else
            {
                cairo_line_to(c, i, i);
                cairo_line_to(c, w - i, i);
            }
            cairo_line_to(c, w - i, h);
        };
        outline();
        paint(c, active ? active_color : inactive_color);
        cairo_fill(c);
        if (line())
        {
            outline();
            paint(c, edge_color);
            cairo_set_line_width(c, 1);
            cairo_stroke(c);
        }

        // Buttons: quiet until the pointer is near, then coloured with their signs.
        static const wf::color_t lit[3] = {{1.0, 0.42, 0.42, 1}, {0.95, 0.76, 0.31, 1}, {0.44, 0.82, 0.55, 1}};
        const double cy = line() + title_height / 2.0;
        for (int b = 0; b < 3; b++)
        {
            if (dialog && b == 1) continue;
            const double cx = line() + FIRST + BTN / 2.0 + b * (BTN + GAP);
            cairo_new_path(c);
            cairo_arc(c, cx, cy, BTN / 2.0, 0, 2 * M_PI);
            if (over_buttons) paint(c, lit[b], pressed == b ? 0.7 : 1);
            else paint(c, button_color, active ? 1 : 0.55);
            cairo_fill(c);
            if (!over_buttons) continue;
            cairo_set_source_rgba(c, 0.1, 0.07, 0.06, 0.85);
            cairo_set_line_width(c, 1.5);
            cairo_set_line_cap(c, CAIRO_LINE_CAP_ROUND);
            const double s = 2.7;
            if (b == 0)
            {
                cairo_move_to(c, cx - s, cy - s); cairo_line_to(c, cx + s, cy + s);
                cairo_move_to(c, cx + s, cy - s); cairo_line_to(c, cx - s, cy + s);
            } else
            {
                cairo_move_to(c, cx - s - 0.6, cy); cairo_line_to(c, cx + s + 0.6, cy);
                if (b == 2) { cairo_move_to(c, cx, cy - s - 0.6); cairo_line_to(c, cx, cy + s + 0.6); }
            }
            cairo_stroke(c);
        }

        const int side = FIRST + 3 * (BTN + GAP) + 10;
        if (w > 2 * side + 40)
        {
            auto layout = pango_cairo_create_layout(c);
            auto fd = pango_font_description_from_string(((std::string)font).c_str());
            pango_font_description_set_absolute_size(fd, 13 * PANGO_SCALE);
            pango_font_description_set_weight(fd, PANGO_WEIGHT_SEMIBOLD);
            pango_layout_set_font_description(layout, fd);
            pango_layout_set_text(layout, title.c_str(), title.size());
            pango_layout_set_single_paragraph_mode(layout, true);
            pango_layout_set_ellipsize(layout, PANGO_ELLIPSIZE_END);
            pango_layout_set_width(layout, (w - 2 * side) * PANGO_SCALE);
            pango_layout_set_alignment(layout, PANGO_ALIGN_CENTER);
            int tw, th;
            pango_layout_get_pixel_size(layout, &tw, &th);
            cairo_move_to(c, side, std::round(cy - th / 2.0));
            paint(c, active ? text_color : faint_color);
            pango_cairo_show_layout(c, layout);
            pango_font_description_free(fd);
            g_object_unref(layout);
        }
        cairo_destroy(c);
        cairo_surface_flush(surface);
        cairo_surface_upload_to_texture(surface, bar);
        cairo_surface_destroy(surface);
    }

    void render(const wf::render_target_t& fb, const wf::region_t& region)
    {
        auto view = _view.lock();
        if (!view || (m.top <= 0) || (size.width <= 0)) return;

        const int l = line();
        const wf::geometry_t frame{offset().x + m.left - l, offset().y + m.left - l, size.width - 2 * (m.left - l), size.height - 2 * (m.left - l)};
        const wf::geometry_t top{frame.x, frame.y, frame.width, title_height + l};
        OpenGL::render_begin(fb);
        draw_bar(top.width, top.height, fb.scale, view->activated, view->get_title());
        OpenGL::render_end();

        OpenGL::render_begin(fb);
        for (const auto& box : region)
        {
            fb.logic_scissor(wlr_box_from_pixman_box(box));
            OpenGL::render_texture(bar.tex, fb, top, glm::vec4(1.0f), OpenGL::TEXTURE_TRANSFORM_INVERT_Y);
            if (l)
            {
                const auto proj = fb.get_orthographic_projection();
                const int y = top.y + top.height, h = frame.height - top.height;
                OpenGL::render_rectangle({frame.x, y, 1, h}, edge_color, proj);
                OpenGL::render_rectangle({frame.x + frame.width - 1, y, 1, h}, edge_color, proj);
                OpenGL::render_rectangle({frame.x + 1, frame.y + frame.height - 1, frame.width - 2, 1}, edge_color, proj);
            }
        }
        OpenGL::render_end();
    }

    class instance_t : public wf::scene::render_instance_t
    {
        std::shared_ptr<orion_deco_node_t> self;
        wf::scene::damage_callback push;
        wf::signal::connection_t<wf::scene::node_damage_signal> on_damage = [=] (wf::scene::node_damage_signal *d) { push(d->region); };

      public:
        instance_t(orion_deco_node_t *s, wf::scene::damage_callback p) : self(std::dynamic_pointer_cast<orion_deco_node_t>(s->shared_from_this())), push(p) { s->connect(&on_damage); }
        void schedule_instructions(std::vector<wf::scene::render_instruction_t>& out, const wf::render_target_t& target, wf::region_t& damage) override
        {
            wf::region_t ours{self->get_bounding_box()};
            ours ^= self->client();
            ours &= damage;
            if (!ours.empty()) out.push_back(wf::scene::render_instruction_t{.instance = this, .target = target, .damage = std::move(ours)});
        }
        void render(const wf::render_target_t& target, const wf::region_t& region) override { self->render(target, region); }
    };
    void gen_render_instances(std::vector<wf::scene::render_instance_uptr>& out, wf::scene::damage_callback push, wf::output_t*) override { out.push_back(std::make_unique<instance_t>(this, push)); }

    // ── Pointer and touch ───────────────────────────────────────────────────
    wf::geometry_t client() const { return {0, 0, std::max(0, size.width - m.left - m.right), std::max(0, size.height - m.top - m.bottom)}; }

    std::optional<wf::scene::input_node_t> find_node_at(const wf::pointf_t& p) override
    {
        auto view = _view.lock();
        const wf::point_t q{int(std::floor(p.x)), int(std::floor(p.y))};
        if (!view || !view->is_mapped() || !(get_bounding_box() & q) || (client() & q)) return {};
        return wf::scene::input_node_t{.node = this, .local_coords = p - wf::pointf_t{offset()}};
    }
    pointer_interaction_t& pointer_interaction() override { return *this; }
    touch_interaction_t& touch_interaction() override { return *this; }

    uint32_t edges() const
    {
        if (!m.left) return 0;
        const int x = at.x, y = at.y, w = size.width, h = size.height;
        uint32_t e = 0;
        const bool near_x = (x < GRIP) || (x >= w - GRIP), near_y = (y < GRIP) || (y >= h - GRIP);
        if (!near_x && !near_y) return 0;
        if (x < (near_y ? CORNER : GRIP)) e |= WLR_EDGE_LEFT;
        if (x >= w - (near_y ? CORNER : GRIP)) e |= WLR_EDGE_RIGHT;
        if (y < (near_x ? CORNER : GRIP)) e |= WLR_EDGE_TOP;
        if (y >= h - (near_x ? CORNER : GRIP)) e |= WLR_EDGE_BOTTOM;
        return e;
    }
    int button_at() const
    {
        const int x = at.x - m.left - FIRST + GAP / 2, y = at.y - m.left - (title_height - BTN) / 2;
        if ((x < 0) || (y < -6) || (y > BTN + 6)) return -1;
        const int b = x / (BTN + GAP);
        return (b > 2) || (dialog && b == 1) ? -1 : b;
    }
    void look()
    {
        const int b = edges() ? -1 : button_at();
        if ((b != hovered) || (over_buttons != (b >= 0))) { hovered = b; over_buttons = b >= 0; redraw(); }
        static const std::map<uint32_t, const char*> shape = {{WLR_EDGE_LEFT, "w-resize"}, {WLR_EDGE_RIGHT, "e-resize"}, {WLR_EDGE_TOP, "n-resize"}, {WLR_EDGE_BOTTOM, "s-resize"},
            {WLR_EDGE_TOP | WLR_EDGE_LEFT, "nw-resize"}, {WLR_EDGE_TOP | WLR_EDGE_RIGHT, "ne-resize"}, {WLR_EDGE_BOTTOM | WLR_EDGE_LEFT, "sw-resize"}, {WLR_EDGE_BOTTOM | WLR_EDGE_RIGHT, "se-resize"}};
        auto s = shape.find(edges());
        wf::get_core().set_cursor(s == shape.end() ? "default" : s->second);
    }
    void motion(wf::pointf_t p)
    {
        const wf::point_t q{int(p.x), int(p.y)};
        auto view = _view.lock();
        if (grabbed && view && (std::abs(q.x - at.x) + std::abs(q.y - at.y) > 1)) { grabbed = false; return wf::get_core().default_wm->move_request(view); }
        if (grabbed) return;
        at = q;
        look();
    }
    void toggle_max(wayfire_toplevel_view view) { wf::get_core().default_wm->tile_request(view, view->pending_tiled_edges() == wf::TILED_EDGES_ALL ? 0 : wf::TILED_EDGES_ALL); }
    void press(bool down, uint32_t time)
    {
        auto view = _view.lock();
        if (!view) return;
        if (down)
        {
            if (uint32_t e = edges()) return wf::get_core().default_wm->resize_request(view, e);
            pressed = button_at();
            if (pressed >= 0) return redraw();
            if (time - last_press < 350) { last_press = 0; return toggle_max(view); }
            last_press = time;
            grabbed = true;
            return;
        }
        grabbed = false;
        const int was = pressed;
        pressed = -1;
        redraw();
        if ((was < 0) || (was != button_at())) return;
        if (was == 0) view->close();
        else if (was == 1) wf::get_core().default_wm->minimize_request(view, true);
        else toggle_max(view);
    }
    void leave()
    {
        grabbed = false; pressed = hovered = -1; over_buttons = false; at = {-1, -1};
        redraw();
    }
    void handle_pointer_enter(wf::pointf_t p) override { motion(p - wf::pointf_t{offset()}); }
    void handle_pointer_motion(wf::pointf_t p, uint32_t) override { motion(p - wf::pointf_t{offset()}); }
    void handle_pointer_leave() override { leave(); }
    void handle_pointer_button(const wlr_pointer_button_event& ev) override { if (ev.button == BTN_LEFT) press(ev.state == WLR_BUTTON_PRESSED, ev.time_msec); }
    void handle_touch_down(uint32_t time, int, wf::pointf_t p) override { motion(p - wf::pointf_t{offset()}); press(true, time); }
    void handle_touch_up(uint32_t time, int, wf::pointf_t) override { press(false, time); leave(); }
    void handle_touch_motion(uint32_t, int, wf::pointf_t p) override { motion(p - wf::pointf_t{offset()}); }
};

class orion_decorator_t : public wf::custom_data_t
{
    wayfire_toplevel_view view;
    std::shared_ptr<orion_deco_node_t> node;
    void sync() { node->sync(wf::dimensions(view->get_geometry()), view->toplevel()->current()); }
    wf::signal::connection_t<wf::view_activated_state_signal> on_active = [=] (auto) { node->redraw(); };
    wf::signal::connection_t<wf::view_geometry_changed_signal> on_geometry = [=] (auto) { sync(); };
    wf::signal::connection_t<wf::view_fullscreen_signal> on_fullscreen = [=] (auto) { sync(); };

  public:
    orion_decorator_t(wayfire_toplevel_view v) : view(v), node(std::make_shared<orion_deco_node_t>(v))
    {
        node->sync(wf::dimensions(v->get_pending_geometry()), v->toplevel()->pending());
        wf::scene::add_back(v->get_surface_root_node(), node);
        v->connect(&on_active); v->connect(&on_geometry); v->connect(&on_fullscreen);
    }
    ~orion_decorator_t() { wf::scene::remove_child(node); }
    wf::decoration_margins_t margins(const wf::toplevel_state_t& s) { return margins_for(s, node->title_height); }
};

class orion_deco_t : public wf::plugin_interface_t
{
    wf::view_matcher_t ignore{"orion-deco/ignore_views"};

    wf::signal::connection_t<wf::txn::new_transaction_signal> on_tx = [=] (wf::txn::new_transaction_signal *ev)
    {
        for (const auto& obj : ev->tx->get_objects())
        {
            auto top = std::dynamic_pointer_cast<wf::toplevel_t>(obj);
            if (!top) continue;
            if (auto d = top->get_data<orion_decorator_t>()) { top->pending().margins = d->margins(top->pending()); continue; }
            if (top->current().mapped || !top->pending().mapped) continue;
            auto view = wf::find_view_for_toplevel(top);
            if (view && wanted(view)) add(view);
        }
    };
    wf::signal::connection_t<wf::view_decoration_state_updated_signal> on_state = [=] (wf::view_decoration_state_updated_signal *ev) { update(ev->view); };

    bool wanted(wayfire_toplevel_view v) { return v->should_be_decorated() && !ignore.matches(v); }
    void add(wayfire_toplevel_view v)
    {
        auto top = v->toplevel();
        if (top->get_data<orion_decorator_t>()) return;
        top->store_data(std::make_unique<orion_decorator_t>(v));
        auto& p = top->pending();
        p.margins = top->get_data<orion_decorator_t>()->margins(p);
        if (!p.fullscreen && !p.tiled_edges)
        {
            p.geometry = wf::expand_geometry_by_margins(p.geometry, p.margins);
            if (v->get_output())
            {
                const auto area = v->get_output()->workarea->get_workarea();
                // Windows programs often open at 0,0, half under the top bar. Put those in the middle instead.
                if ((p.geometry.x < area.x + 24) && (p.geometry.y < area.y + 24))
                {
                    p.geometry.x = area.x + std::max(0, (area.width - p.geometry.width) / 2);
                    p.geometry.y = area.y + std::max(0, (area.height - p.geometry.height) / 2);
                }
                p.geometry = wf::clamp(p.geometry, area);
            }
        }
    }
    void drop(wayfire_toplevel_view v)
    {
        if (!v->toplevel()->get_data<orion_decorator_t>()) return;
        v->toplevel()->erase_data<orion_decorator_t>();
        auto& p = v->toplevel()->pending();
        if (!p.fullscreen && !p.tiled_edges) p.geometry = wf::shrink_geometry_by_margins(p.geometry, p.margins);
        p.margins = {0, 0, 0, 0};
    }
    void update(wayfire_view view)
    {
        auto v = wf::toplevel_cast(view);
        if (!v) return;
        wanted(v) ? add(v) : drop(v);
        wf::get_core().tx_manager->schedule_object(v->toplevel());
    }

  public:
    void init() override
    {
        wf::get_core().connect(&on_state);
        wf::get_core().tx_manager->connect(&on_tx);
        for (auto& v : wf::get_core().get_all_views()) update(v);
    }
    void fini() override
    {
        for (auto view : wf::get_core().get_all_views())
            if (auto v = wf::toplevel_cast(view)) { drop(v); wf::get_core().tx_manager->schedule_object(v->toplevel()); }
    }
};

DECLARE_WAYFIRE_PLUGIN(orion_deco_t);
