// orion-xarea <file> : tells X programs which part of each screen the top bar and the dock leave free.
// Wine asks for this once, when the first Windows program starts. Without an answer it takes the whole screen,
// and programs like Spotify then open as large as that, over the bar and the dock.
// The file comes from wm/orion-deco.cpp and has a line "x y width height" for every screen.
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <xcb/xcb.h>

int main(int argc, char **argv)
{
    uint32_t v[32], n = 0;
    FILE *f = argc > 1 ? fopen(argv[1], "r") : NULL;
    if (!f) return 1;
    while (n < 32 && fscanf(f, "%u", &v[n]) == 1) n++;
    fclose(f);
    n -= n % 4;
    xcb_connection_t *c = xcb_connect(NULL, NULL);
    if (!n || xcb_connection_has_error(c)) return 1;
    const xcb_window_t root = xcb_setup_roots_iterator(xcb_get_setup(c)).data->root;
    const char *names[] = {"_GTK_WORKAREAS_D0", "_NET_WORKAREA"};
    for (int i = 0; i < 2; i++)
    {
        xcb_intern_atom_reply_t *a = xcb_intern_atom_reply(c, xcb_intern_atom(c, 0, strlen(names[i]), names[i]), NULL);
        if (a) xcb_change_property(c, XCB_PROP_MODE_REPLACE, root, a->atom, XCB_ATOM_CARDINAL, 32, i ? 4 : n, v);
    }
    xcb_flush(c);
    xcb_disconnect(c);
    return 0;
}
