// Title bars for windows that don't draw their own: Windows apps, Android apps, the terminal.
// A bar takes the colour of the app below it, so the two read as one window. Windows programs get the
// bar they were made for (title on the left, three flat buttons on the right); the rest match
// qml/Orion/Ui/AppWindow.qml. Every floating window also gets round corners and a fine outline, and
// the grey frame Wine paints where real Windows has an invisible resize edge is painted over with the app's own colours next to it. Grown from Wayfire 0.9's "decoration" plugin,
// Copyright (c) 2018 Ilia Bozhinov and the Wayfire contributors, MIT licence.
#include <algorithm>
#include <cairo.h>
#include <cctype>
#include <cmath>
#include <fstream>
#include <linux/input-event-codes.h>
#include <pango/pangocairo.h>
#include <wayfire/core.hpp>
#include <wayfire/matcher.hpp>
#include <wayfire/nonstd/wlroots-full.hpp>
#include <wayfire/opengl.hpp>
#include <wayfire/output.hpp>
#include <wayfire/output-layout.hpp>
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
#include <wayfire/util.hpp>
#include <wayfire/view.hpp>
#include <wayfire/view-transform.hpp>
#include <wayfire/window-manager.hpp>
#include <wayfire/workarea.hpp>

namespace
{
constexpr int GRIP = 6;        // invisible edge outside the window, wide enough to grab
constexpr int CORNER = 16;
constexpr int BTN = 14, GAP = 8, FIRST = 14;   // same sizes as AppWindow.qml
constexpr double RADIUS = 11;
constexpr int WIN_TITLE = 32, WIN_BTN = 46;    // a Windows 11 title bar
constexpr int WINE_EDGE = 4;                   // how thick Wine's own frame is
constexpr uint8_t WINE_KEY[3] = {211, 214, 219};   // its colour: "ActiveBorder" in orion-installer

wf::decoration_margins_t margins_for(const wf::toplevel_state_t& state, int title)
{
    if (state.fullscreen) return {0, 0, 0, 0};
    const int g = state.tiled_edges ? 0 : GRIP;
    return wf::decoration_margins_t{.left = g, .right = g, .bottom = g, .top = title + g};
}

void paint(cairo_t *c, wf::color_t k, double a = 1) { cairo_set_source_rgba(c, k.r, k.g, k.b, k.a * a); }
bool is_light(wf::color_t k) { return 0.299 * k.r + 0.587 * k.g + 0.114 * k.b > 0.55; }

bool is_windows_app(std::string id)
{
    return (id.size() > 4) && (strcasecmp(id.c_str() + id.size() - 4, ".exe") == 0);
}

const char *vertex = R"(#version 100
attribute highp vec2 position;
attribute highp vec2 uvPosition;
varying highp vec2 uvpos;
varying highp vec2 at;
uniform mat4 MVP;
void main() { gl_Position = MVP * vec4(position, 0.0, 1.0); uvpos = uvPosition; at = position; })";
const char *fragment = R"(#version 100
@builtin_ext@
precision highp float;
@builtin@
varying highp vec2 uvpos;
varying highp vec2 at;
uniform vec4 box;
uniform vec4 edge;
uniform float radius;
uniform float scale;
uniform vec4 veil;
uniform vec4 keep;
uniform vec2 pixel;
void main()
{
    vec2 half_size = box.zw * 0.5;
    vec2 q = abs(at - box.xy - half_size) - half_size + radius;
    float d = (length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius) * scale;
    vec4 c = mix(get_pixel(uvpos + (clamp(at, keep.xy, keep.zw) - at) * pixel), vec4(veil.rgb, 1.0), veil.a);
    float line = clamp(d + 1.5, 0.0, 1.0) * edge.a;
    c = vec4(mix(c.rgb, edge.rgb * c.a, line), c.a);
    gl_FragColor = c * clamp(0.5 - d, 0.0, 1.0);
})";
std::unique_ptr<OpenGL::program_t> round_program;
}

// Round corners, a fine outline, and nothing outside the window's visible part.
class orion_frame_node_t : public wf::scene::transformer_base_node_t
{
  public:
    std::weak_ptr<wf::toplevel_view_interface_t> view;
    wf::geometry_t box{0, 0, 0, 0};
    bool light = false, square = false;
    std::array<int, 4> over{};         // how much to paint over: left, top, right, bottom
    std::optional<wf::color_t> veil;   // shown instead of the app until it has drawn something

    orion_frame_node_t(wayfire_toplevel_view v) : transformer_base_node_t(false) { view = v->weak_from_this(); }
    std::string stringify() const override { return "orion-frame"; }
    wf::geometry_t middle() const { return {box.x + 12, box.y + 12, std::max(0, box.width - 24), std::max(0, box.height - 24)}; }
    bool opaque()
    {
        auto v = view.lock();
        auto s = v ? v->get_wlr_surface() : nullptr;
        if (!s) return false;
        pixman_box32_t all{0, 0, s->current.width, s->current.height};
        return pixman_region32_contains_rectangle(&s->opaque_region, &all) == PIXMAN_REGION_IN;
    }

    class instance_t : public wf::scene::transformer_render_instance_t<orion_frame_node_t>
    {
      public:
        using transformer_render_instance_t::transformer_render_instance_t;
        void schedule_instructions(std::vector<wf::scene::render_instruction_t>& out, const wf::render_target_t& target, wf::region_t& damage) override
        {
            transformer_render_instance_t::schedule_instructions(out, target, damage);
            if (self->opaque()) damage ^= self->middle();   // nothing below that part needs drawing
        }
        void render(const wf::render_target_t& target, const wf::region_t& damage) override
        {
            const auto all = self->get_children_bounding_box();
            auto tex = get_texture(target.scale);
            const auto proj = target.get_orthographic_projection();
            wf::region_t inner = damage & self->middle(), rim = damage ^ self->middle();
            if (self->veil) { inner.clear(); rim = damage; }
            OpenGL::render_begin(target);
            if (!inner.empty())
            {
                OpenGL::render_texture(tex, target, all, glm::vec4(1.0f), OpenGL::RENDER_FLAG_CACHED);
                for (const auto& b : inner) { target.logic_scissor(wlr_box_from_pixman_box(b)); OpenGL::draw_cached(); }
                OpenGL::clear_cached();
            }
            if (!rim.empty())
            {
                const float x1 = all.x, y1 = all.y, x2 = all.x + all.width, y2 = all.y + all.height;
                const float pos[] = {x1, y2, x2, y2, x2, y1, x1, y1}, uv[] = {0, 0, 1, 0, 1, 1, 0, 1};
                auto& p = *round_program;
                p.use(tex.type);
                p.set_active_texture(tex);
                p.attrib_pointer("position", 2, 0, pos);
                p.attrib_pointer("uvPosition", 2, 0, uv);
                p.uniformMatrix4f("MVP", proj);
                p.uniform4f("box", {float(self->box.x), float(self->box.y), float(self->box.width), float(self->box.height)});
                p.uniform4f("edge", self->square ? glm::vec4(0) : self->light ? glm::vec4(0, 0, 0, 0.2) : glm::vec4(1, 1, 1, 0.15));
                p.uniform4f("veil", self->veil ? glm::vec4(self->veil->r, self->veil->g, self->veil->b, 1) : glm::vec4(0));
                p.uniform1f("radius", self->square ? 0 : RADIUS);
                p.uniform1f("scale", target.scale);
                auto lo = [] (float edge, int n) { return n ? edge + n + 0.5f : -1e6f; };
                auto hi = [] (float edge, int n) { return n ? edge - n - 0.5f : 1e6f; };
                const auto& o = self->over;
                p.uniform4f("keep", {lo(x1, o[0]), lo(y1, o[1]), hi(x2, o[2]), hi(y2, o[3])});
                p.uniform2f("pixel", 1.0f / all.width, -1.0f / all.height);
                for (const auto& b : rim) { target.logic_scissor(wlr_box_from_pixman_box(b)); GL_CALL(glDrawArrays(GL_TRIANGLE_FAN, 0, 4)); }
                p.deactivate();
            }
            OpenGL::render_end();
        }
    };
    void gen_render_instances(std::vector<wf::scene::render_instance_uptr>& out, wf::scene::damage_callback push, wf::output_t *shown_on) override
    { out.push_back(std::make_unique<instance_t>(this, push, shown_on)); }
};

class orion_deco_node_t : public wf::scene::node_t, public wf::pointer_interaction_t, public wf::touch_interaction_t
{
    std::weak_ptr<wf::toplevel_view_interface_t> _view;
    wf::simple_texture_t bar;
    std::string drawn;                    // what the bar texture shows now
    int hovered = -1, pressed = -1;       // 0 close, 1 minimise, 2 maximise
    bool over_buttons = false, grabbed = false, full = false;
    uint32_t last_press = 0;
    wf::point_t at{-1, -1};
    const bool dialog;

    wf::option_wrapper_t<wf::color_t> bar_color{"orion-deco/bar_color"};
    wf::option_wrapper_t<std::string> font{"orion-deco/font"};
    wf::signal::connection_t<wf::view_title_changed_signal> on_title = [=] (auto) { redraw(); };

    wf::option_wrapper_t<int> title_height{"orion-deco/title_height"};

  public:
    const bool win;                       // looks like a Windows title bar
    std::optional<wf::color_t> seen;      // the colour at the top of the app
    wf::dimensions_t size{0, 0};
    int title() const { return win ? WIN_TITLE : title_height; }
    wf::color_t base() const { return seen ? *seen : (wf::color_t)bar_color; }
    wf::decoration_margins_t m{0, 0, 0, 0};

    orion_deco_node_t(wayfire_toplevel_view view) : node_t(false), dialog(view->parent != nullptr), win(is_windows_app(view->get_app_id()))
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
        m = margins_for(state, title());
        full = state.tiled_edges == wf::TILED_EDGES_ALL;
        redraw();
    }

    // ── Drawing ─────────────────────────────────────────────────────────────
    void draw_bar(int w, int h, double scale, bool active, const std::string& name)
    {
        const wf::color_t back = base(), ink = is_light(back) ? wf::color_t{0.10, 0.11, 0.14, 1} : wf::color_t{0.94, 0.95, 0.97, 1};
        const std::string key = std::to_string(w) + "/" + std::to_string(h) + "/" + std::to_string(scale) + "/" + std::to_string(active) + std::to_string(over_buttons) + std::to_string(full) +
            std::to_string(hovered) + std::to_string(pressed) + "/" + std::to_string(back.r) + std::to_string(back.g) + std::to_string(back.b) + name;
        if (key == drawn) return;
        drawn = key;

        auto surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, std::max(1, int(std::lround(w * scale))), std::max(1, int(std::lround(h * scale))));
        auto c = cairo_create(surface);
        cairo_scale(c, scale, scale);
        paint(c, back);
        cairo_paint(c);

        const double cy = std::floor(h / 2.0);
        const int left = win ? 14 : FIRST + 3 * (BTN + GAP) + 10, right = win ? (dialog ? 1 : 3) * WIN_BTN + 12 : left;
        if (win) windows_buttons(c, w, h, cy, active, ink);
        else orion_buttons(c, cy, active, ink);

        if (w > left + right + 30)
        {
            auto layout = pango_cairo_create_layout(c);
            auto fd = pango_font_description_from_string(win ? "Orion UI, Inter" : ((std::string)font).c_str());
            pango_font_description_set_absolute_size(fd, (win ? 12.5 : 13) * PANGO_SCALE);
            pango_font_description_set_weight(fd, win ? PANGO_WEIGHT_NORMAL : PANGO_WEIGHT_SEMIBOLD);
            pango_layout_set_font_description(layout, fd);
            pango_layout_set_text(layout, name.c_str(), name.size());
            pango_layout_set_single_paragraph_mode(layout, true);
            pango_layout_set_ellipsize(layout, PANGO_ELLIPSIZE_END);
            pango_layout_set_width(layout, (w - left - right) * PANGO_SCALE);
            pango_layout_set_alignment(layout, win ? PANGO_ALIGN_LEFT : PANGO_ALIGN_CENTER);
            int tw, th;
            pango_layout_get_pixel_size(layout, &tw, &th);
            cairo_move_to(c, left, std::round(cy - th / 2.0));
            paint(c, ink, active ? 1 : 0.5);
            pango_cairo_show_layout(c, layout);
            pango_font_description_free(fd);
            g_object_unref(layout);
        }
        cairo_destroy(c);
        cairo_surface_flush(surface);
        cairo_surface_upload_to_texture(surface, bar);
        cairo_surface_destroy(surface);
    }

    // Thin signs on the right that light up one at a time, like the ones Discord or Claude draw themselves.
    void windows_buttons(cairo_t *c, int w, int h, double cy, bool active, wf::color_t ink)
    {
        for (int b = 0; b < 3; b++)
        {
            if (dialog && b) continue;
            const double x = w - WIN_BTN * (b == 0 ? 1 : b == 1 ? 3 : 2), cx = x + WIN_BTN / 2.0, s = 5;
            const bool lit = hovered == b;
            if (lit)
            {
                cairo_rectangle(c, x, 0, WIN_BTN, h);
                if (b == 0) paint(c, {0.77, 0.17, 0.11, 1}, pressed == b ? 0.85 : 1);
                else paint(c, ink, pressed == b ? 0.06 : 0.1);
                cairo_fill(c);
            }
            paint(c, lit && (b == 0) ? wf::color_t{1, 1, 1, 1} : ink, active || lit ? 1 : 0.45);
            cairo_set_line_width(c, 1);
            if (b == 0)
            {
                cairo_move_to(c, cx - s, cy - s); cairo_line_to(c, cx + s, cy + s);
                cairo_move_to(c, cx + s, cy - s); cairo_line_to(c, cx - s, cy + s);
            } else if (b == 1) { cairo_move_to(c, cx - s, cy + 0.5); cairo_line_to(c, cx + s, cy + 0.5); }
            else if (!full) cairo_rectangle(c, cx - s + 0.5, cy - s + 0.5, 2 * s - 1, 2 * s - 1);
            else
            {
                cairo_rectangle(c, cx - s + 0.5, cy - s + 2.5, 7, 7);
                cairo_move_to(c, cx - s + 2.5, cy - s + 2.5); cairo_line_to(c, cx - s + 2.5, cy - s + 0.5);
                cairo_line_to(c, cx + s - 0.5, cy - s + 0.5); cairo_line_to(c, cx + s - 0.5, cy - s + 7.5);
                cairo_line_to(c, cx - s + 7.5, cy - s + 7.5);
            }
            cairo_stroke(c);
        }
    }

    // Quiet until the pointer is near, then coloured with their signs.
    void orion_buttons(cairo_t *c, double cy, bool active, wf::color_t ink)
    {
        static const wf::color_t lit[3] = {{1.0, 0.42, 0.42, 1}, {0.95, 0.76, 0.31, 1}, {0.44, 0.82, 0.55, 1}};
        for (int b = 0; b < 3; b++)
        {
            if (dialog && b == 1) continue;
            const double cx = FIRST + BTN / 2.0 + b * (BTN + GAP);
            cairo_new_path(c);
            cairo_arc(c, cx, cy, BTN / 2.0, 0, 2 * M_PI);
            if (over_buttons) paint(c, lit[b], pressed == b ? 0.7 : 1);
            else paint(c, ink, active ? 0.2 : 0.11);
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
    }

    void render(const wf::render_target_t& fb, const wf::region_t& region)
    {
        auto view = _view.lock();
        if (!view || (m.top <= 0) || (size.width <= 0)) return;
        const wf::geometry_t top{0, -title(), client().width, title()};
        OpenGL::render_begin(fb);
        draw_bar(top.width, top.height, fb.scale, view->activated, view->get_title());
        OpenGL::render_end();

        OpenGL::render_begin(fb);
        for (const auto& box : region)
        {
            fb.logic_scissor(wlr_box_from_pixman_box(box));
            OpenGL::render_texture(bar.tex, fb, top, glm::vec4(1.0f), OpenGL::TEXTURE_TRANSFORM_INVERT_Y);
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
        if (win)
        {
            const int x = size.width - m.right - 1 - at.x, y = at.y - m.left;
            if ((x < 0) || (y < 0) || (y >= title())) return -1;
            const int b = x / WIN_BTN;
            return (b > 2) || (dialog && b) ? -1 : b == 0 ? 0 : 3 - b;   // from the right: close, maximise, minimise
        }
        const int x = at.x - m.left - FIRST + GAP / 2, y = at.y - m.left - (title() - BTN) / 2;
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
    std::weak_ptr<wf::toplevel_view_interface_t> held;
    std::shared_ptr<orion_deco_node_t> bar;       // not there for windows that draw their own
    std::shared_ptr<orion_frame_node_t> frame;    // only while the window floats
    // Where Wine painted its frame into the picture: left, top, right, bottom. The window keeps its size, the frame node hides it.
    using sides_t = std::array<int, 4>;
    sides_t over{};
    static std::map<std::pair<std::string, bool>, sides_t>& known() { static std::map<std::pair<std::string, bool>, sides_t> k; return k; }   // so it is never seen twice
    uint32_t tiled = 0;
    uint32_t born = 0;
    bool drew = false;                            // the app has put something in its window
    bool judged = false;                          // and it is known whether that is more than one flat colour
    wf::option_wrapper_t<wf::color_t> bar_color{"orion-deco/bar_color"};
    wf::wl_idle_call again, resync;
    bool light = false;

    // ── What colour is the app? ─────────────────────────────────────────────
    wlr_surface *surface = nullptr;
    int looks = 0;
    wf::wl_timer<false> timer;
    wf::wl_listener_wrapper on_commit, on_gone;

    void watch(wayfire_toplevel_view view)
    {
        auto s = view->get_wlr_surface();
        if (s == surface) return;
        unwatch();
        if (!(surface = s)) return;
        on_commit.set_callback([=] (void*) { arm(); });
        on_commit.connect(&s->events.commit);
        on_gone.set_callback([=] (void*) { unwatch(); });
        on_gone.connect(&s->events.destroy);
        looks = 0;
        arm();
    }
    void unwatch() { on_commit.disconnect(); on_gone.disconnect(); timer.disconnect(); again.disconnect(); resync.disconnect(); surface = nullptr; }
    // Reading pixels back makes the graphics chip wait, which shows as a hitch in whatever is moving.
    void arm()   // soon after the window first draws, seldom after that, never while nothing changes
    {
        if (!timer.is_connected()) timer.set_timeout(looks < 4 ? 60 : looks < 12 ? 300 : !judged ? 1000 : 15000, [=] () { looks++; look(); });
    }
    void look()
    {
        auto view = held.lock();
        if (!view || !view->is_mapped() || !surface || (surface != view->get_wlr_surface())) return;
        auto picture = wlr_surface_get_texture(surface);
        const int w = surface->current.width, h = surface->current.height;
        if (!picture || (w < 40) || (h < 40)) return;

        wlr_fbox part;
        wlr_surface_get_buffer_source_box(surface, &part);
        const wf::texture_t tex{picture, part};
        static wf::render_target_t dot;
        using rgb = std::array<uint8_t, 3>;
        auto pixel = [&] (int x, int y) -> rgb
        {
            uint8_t v[4] = {0, 0, 0, 0};
            OpenGL::render_begin();
            dot.allocate(1, 1);
            dot.geometry = {x, y, 1, 1};
            OpenGL::render_end();
            OpenGL::render_begin(dot);
            OpenGL::clear({0, 0, 0, 1});
            OpenGL::render_texture(tex, dot, {0, 0, w, h});
            GL_CALL(glBindFramebuffer(GL_FRAMEBUFFER, dot.fb));   // render_begin binds it for drawing only
            GL_CALL(glReadPixels(0, 0, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, v));
            OpenGL::render_end();
            return {v[0], v[1], v[2]};
        };

        const auto state = view->toplevel()->current();
        auto& next = view->toplevel()->pending();
        const bool calm = (next.tiled_edges == state.tiled_edges) && (next.fullscreen == state.fullscreen) && (next.geometry == state.geometry);
        if (!bar && calm && !state.fullscreen && is_windows_app(view->get_app_id()))
        {
            // Its third pixel has a colour of its own, and the app begins after the fourth.
            auto key = [&] (int x, int y) { auto p = pixel(x, y); return (std::abs(p[0] - WINE_KEY[0]) < 3) && (std::abs(p[1] - WINE_KEY[1]) < 3) && (std::abs(p[2] - WINE_KEY[2]) < 3); };
            auto wines = [&] (int x, int y, int dx, int dy) { return key(x, y) && !key(x + dx * 4, y + dy * 4); };
            const int a = w / 3, b = w * 3 / 4, c = h / 3, d = h * 3 / 4;
            sides_t now{wines(2, c, 1, 0) || wines(2, d, 1, 0) ? WINE_EDGE : 0, wines(a, 2, 0, 1) || wines(b, 2, 0, 1) ? WINE_EDGE : 0,
                wines(w - 3, c, -1, 0) || wines(w - 3, d, -1, 0) ? WINE_EDGE : 0, wines(a, h - 3, 0, -1) || wines(b, h - 3, 0, -1) ? WINE_EDGE : 0};
            // Chrome-like apps leave a few black lines between their picture and the frame when they are maximised.
            auto black = [&] (int y) { return (pixel(a, y) == rgb{0, 0, 0}) && (pixel(b, y) == rgb{0, 0, 0}); };
            if (now[3]) { int n = now[3]; while ((n < 12) && black(h - 1 - n)) n++; if (n < 12) now[3] = n; }
            if (now != over) { over = now; known()[{view->get_app_id(), state.tiled_edges != 0}] = now; resync.run_once([=] () { sync(); }); }
        }
        // Windows programs like to put themselves under the top bar, where nobody can reach their buttons.
        if (calm && !state.fullscreen && !state.tiled_edges && view->get_output())
        {
            const auto area = view->get_output()->workarea->get_workarea();
            const int over = area.y - (state.geometry.y + (bar ? GRIP : 0));
            if (over > 0) view->move(state.geometry.x, state.geometry.y + over);
        }

        if (!drew)
        {
            const rgb first = pixel(w / 2, h / 2);
            for (auto p : {pixel(w / 4, h / 4), pixel(w * 3 / 4, h / 4), pixel(w / 3, h / 2), pixel(w * 2 / 3, h * 2 / 3), pixel(w / 2, h * 3 / 4), pixel(w / 2, 12), pixel(w / 5, h * 4 / 5)}) drew |= p != first;
            drew |= (first[0] < 250) || (first[1] < 250) || (first[2] < 250) || (wf::get_current_time() - born > 12000);
            if (!drew) again.run_once([=] () { arm(); });
            else if (frame && frame->veil) { frame->veil.reset(); view->damage(); }
        }

        // Some graphics drivers leave an app's window empty for good. Tell orion-windows, which knows another way to draw it.
        if (!judged)
        {
            bool flat = (w >= 300) && (h >= 200);
            const rgb first = pixel(w / 2, h / 2);
            for (int i = 1; flat && (i <= 8); i++) flat = (pixel(w * i / 9, 20 + (h - 40) * i / 9) == first) && (pixel(w * i / 9, h - 20 - (h - 40) * i / 9) == first);
            if (!flat) judged = true;
            else if (wf::get_current_time() - born > 25000)
            {
                judged = true;
                const std::string id = view->get_app_id();
                const bool tame = is_windows_app(id) && std::all_of(id.begin(), id.end(), [] (unsigned char c) { return std::isalnum(c) || (c == '.') || (c == '-') || (c == '_'); });
                if (tame) wf::get_core().run("/usr/lib/orion/orion-windows --plain " + id);
            } else { again.run_once([=] () { arm(); }); }
        }

        // The colour most of the app's top edge has. A picture or a game has no such colour: keep the last one.
        std::map<rgb, int> votes;
        for (int i = 1; i <= 7; i++) votes[pixel(w * i / 8, std::min(h - 1, 3 + over[1]))]++;
        auto best = std::max_element(votes.begin(), votes.end(), [] (auto& a, auto& b) { return a.second < b.second; });
        if (best->second < 3) return;
        const wf::color_t seen{best->first[0] / 255.0, best->first[1] / 255.0, best->first[2] / 255.0, 1};
        if (bar && !(bar->seen && (*bar->seen == seen))) { bar->seen = seen; bar->redraw(); }
        if (frame && (frame->light != is_light(seen))) { frame->light = is_light(seen); view->damage(); }
        light = is_light(seen);
    }

    void recall(wayfire_toplevel_view view)
    {
        auto k = known().find({view->get_app_id(), view->toplevel()->current().tiled_edges != 0});
        if (!bar && (k != known().end())) over = k->second;
    }

    // ── Keeping up with the window ──────────────────────────────────────────
    void sync()
    {
        auto view = held.lock();
        if (!view) return;
        const auto state = view->toplevel()->current();
        if (bar) bar->sync(wf::dimensions(view->get_geometry()), state);
        const bool floats = !state.fullscreen && !state.tiled_edges;
        if (tiled != state.tiled_edges) { tiled = state.tiled_edges; looks = 0; recall(view); if (surface) arm(); }   // look closely again
        auto chain = view->get_transformed_node();
        const bool wanted = floats || (!state.fullscreen && (over != sides_t{}));
        if (wanted && !frame)
        {
            frame = std::make_shared<orion_frame_node_t>(view);
            frame->light = light;
            if (!drew && !bar && is_windows_app(view->get_app_id()) && !is_light(bar_color)) frame->veil = (wf::color_t)bar_color;   // no white flash on a dark desktop
            chain->add_transformer(frame, wf::TRANSFORMER_2D - 1, "orion-frame");
        } else if (!wanted && frame) { chain->rem_transformer(frame); frame.reset(); }
        if (frame)
        {
            auto box = view->get_geometry();
            if (frame->square == floats) { frame->square = !floats; view->damage(); }
            if (frame->over != over) { frame->over = over; view->damage(); }
            if (bar && floats) box = {box.x + GRIP, box.y + GRIP, box.width - 2 * GRIP, box.height - 2 * GRIP};
            if (box != frame->box) { chain->begin_transform_update(); frame->box = box; chain->end_transform_update(); }
        }
        watch(view);
    }
    wf::signal::connection_t<wf::view_activated_state_signal> on_active = [=] (auto) { if (bar) bar->redraw(); sync(); };
    wf::signal::connection_t<wf::view_geometry_changed_signal> on_geometry = [=] (auto) { sync(); };
    wf::signal::connection_t<wf::view_fullscreen_signal> on_fullscreen = [=] (auto) { sync(); };
    wf::signal::connection_t<wf::view_mapped_signal> on_mapped = [=] (auto) { looks = 0; drew = judged = false; born = wf::get_current_time(); sync(); };

  public:
    const bool has_bar;
    orion_decorator_t(wayfire_toplevel_view v, bool with_bar) : held(v->weak_from_this()), has_bar(with_bar)
    {
        if (!with_bar) recall(v);
        if (with_bar)
        {
            bar = std::make_shared<orion_deco_node_t>(v);
            bar->sync(wf::dimensions(v->get_pending_geometry()), v->toplevel()->pending());
            wf::scene::add_back(v->get_surface_root_node(), bar);
        }
        v->connect(&on_active); v->connect(&on_geometry); v->connect(&on_fullscreen); v->connect(&on_mapped);
        born = wf::get_current_time();
        if (v->is_mapped()) sync();
    }
    ~orion_decorator_t()
    {
        unwatch();
        if (bar) wf::scene::remove_child(bar);
        if (auto view = held.lock(); view && frame) view->get_transformed_node()->rem_transformer(frame);
    }
    wf::decoration_margins_t margins(const wf::toplevel_state_t& s)
    {
        if (bar) return margins_for(s, bar->title());
        return {0, 0, 0, 0};
    }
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
            if (view && (wants_bar(view) || wants_frame(view))) add(view, wants_bar(view));
        }
    };
    // Before this moment there is no telling whether a window comes from a Windows program.
    wf::signal::connection_t<wf::view_mapped_signal> on_map = [=] (wf::view_mapped_signal *ev) { update(ev->view); };
    wf::signal::connection_t<wf::view_decoration_state_updated_signal> on_state = [=] (wf::view_decoration_state_updated_signal *ev) { update(ev->view); };

    // Some programs draw their window's shadow with thin windows of their own. Those must not take the keyboard away from it.
    wf::signal::connection_t<wf::view_focus_request_signal> on_focus = [=] (wf::view_focus_request_signal *ev)
    {
        if (!ev->view || wf::toplevel_cast(ev->view)) return;
        auto s = ev->view->get_wlr_surface();
        if (s && wlr_xwayland_surface_try_from_wlr_surface(s) && (std::min(s->current.width, s->current.height) <= 24)) ev->carried_out = true;
    };

    // Which part of each screen is free, for orion-xarea to pass on to Windows programs.
    void write_area()
    {
        const char *dir = getenv("XDG_RUNTIME_DIR");
        if (!dir) return;
        std::ofstream out(std::string(dir) + "/orion-workarea");
        for (auto o : wf::get_core().output_layout->get_outputs())
        {
            auto a = o->workarea->get_workarea();
            // One pixel more than there is. When a maximised window matches the free area exactly, Telegram forgets to count
            // its own border and comes out 8 pixels too small. It goes below, or above if nothing is reserved below.
            if (a.y + a.height < o->get_relative_geometry().height) a.height++;
            else if (a.y > 0) { a.y--; a.height++; }
            a = a + wf::origin(o->get_layout_geometry());
            out << a.x << " " << a.y << " " << a.width << " " << a.height << "\n";
        }
    }
    wf::signal::connection_t<wf::workarea_changed_signal> on_area = [=] (auto) { write_area(); };
    wf::signal::connection_t<wf::output_added_signal> on_output = [=] (wf::output_added_signal *ev) { ev->output->connect(&on_area); write_area(); };

    bool wants_bar(wayfire_toplevel_view v) { return v->should_be_decorated() && !ignore.matches(v); }
    bool wants_frame(wayfire_toplevel_view v)   // programs from the Windows and old Linux world that draw their own bar
    {
        auto s = v->get_wlr_surface();
        return s && wlr_xwayland_surface_try_from_wlr_surface(s) && (v->role == wf::VIEW_ROLE_TOPLEVEL) && !ignore.matches(v);
    }
    void add(wayfire_toplevel_view v, bool with_bar)
    {
        auto top = v->toplevel();
        if (auto d = top->get_data<orion_decorator_t>())
        {
            if (d->has_bar == with_bar) return;
            drop(v);
        }
        top->store_data(std::make_unique<orion_decorator_t>(v, with_bar));
        auto& p = top->pending();
        p.margins = top->get_data<orion_decorator_t>()->margins(p);
        if (p.fullscreen || p.tiled_edges) return;
        p.geometry = wf::expand_geometry_by_margins(p.geometry, p.margins);
        if (!v->get_output()) return;
        const auto area = v->get_output()->workarea->get_workarea();
        // Windows programs often open at 0,0, half under the top bar. Put those in the middle instead.
        if ((p.geometry.x < area.x + 24) && (p.geometry.y < area.y + 24))
        {
            p.geometry.x = area.x + std::max(0, (area.width - p.geometry.width) / 2);
            p.geometry.y = area.y + std::max(0, (area.height - p.geometry.height) / 2);
        }
        // A dialog of a fixed size can't shrink: its buttons would be cut off.
        const auto least = top->get_min_size(), most = top->get_max_size();
        if ((least.width > 0) && (least == most))
        {
            p.geometry.x = std::max(area.x, std::min(p.geometry.x, area.x + area.width - p.geometry.width));
            p.geometry.y = std::max(area.y, std::min(p.geometry.y, area.y + area.height - p.geometry.height));
        } else { p.geometry = wf::clamp(p.geometry, area); }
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
        if (!v || !v->is_mapped()) return;   // a new window is looked at when it appears: before that it may not have said whose it is
        if (wants_bar(v)) add(v, true); else if (wants_frame(v)) add(v, false); else drop(v);
        wf::get_core().tx_manager->schedule_object(v->toplevel());
    }

  public:
    void init() override
    {
        OpenGL::render_begin();
        round_program = std::make_unique<OpenGL::program_t>();
        round_program->compile(vertex, fragment);
        OpenGL::render_end();
        wf::get_core().connect(&on_state);
        wf::get_core().connect(&on_map);
        wf::get_core().connect(&on_focus);
        wf::get_core().output_layout->connect(&on_output);
        for (auto o : wf::get_core().output_layout->get_outputs()) o->connect(&on_area);
        write_area();
        wf::get_core().tx_manager->connect(&on_tx);
        for (auto& v : wf::get_core().get_all_views()) update(v);
    }
    void fini() override
    {
        for (auto view : wf::get_core().get_all_views())
            if (auto v = wf::toplevel_cast(view)) { drop(v); wf::get_core().tx_manager->schedule_object(v->toplevel()); }
        OpenGL::render_begin();
        round_program->free_resources();
        round_program.reset();
        OpenGL::render_end();
    }
};

DECLARE_WAYFIRE_PLUGIN(orion_deco_t);
