// orion-gpu : what can draw Windows programs on this PC? Prints one line:
//   vulkan [name]   a real graphics chip that DXVK can use. With two chips, the name of the one that saves power.
//   gl              a real graphics chip, too old for DXVK: Wine's own translation draws through OpenGL
//   none            no graphics chip with a driver, as in most virtual machines
// It asks the drivers rather than keeping a list of chips.
#include <dirent.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#define VK_NO_PROTOTYPES
#include <vulkan/vulkan.h>

static int usable(PFN_vkEnumerateDeviceExtensionProperties list, VkPhysicalDevice d, uint32_t api)
{
    if (api >= VK_MAKE_API_VERSION(0, 1, 4, 0)) return 1;
    if (api < VK_MAKE_API_VERSION(0, 1, 3, 0)) return 0;
    uint32_t n = 0;
    int found = 0;
    if (list(d, NULL, &n, NULL) != VK_SUCCESS || !n) return 0;
    VkExtensionProperties *e = calloc(n, sizeof *e);
    if (e && list(d, NULL, &n, e) >= 0)
        for (uint32_t i = 0; i < n; i++) found |= !strcmp(e[i].extensionName, "VK_KHR_maintenance5");   // DXVK 2.7 insists on it
    free(e);
    return found;
}

static int vulkan(void)
{
    void *lib = dlopen("libvulkan.so.1", RTLD_NOW);
    PFN_vkGetInstanceProcAddr get = lib ? (PFN_vkGetInstanceProcAddr)dlsym(lib, "vkGetInstanceProcAddr") : NULL;
    if (!get) return 0;
    PFN_vkCreateInstance create = (PFN_vkCreateInstance)get(NULL, "vkCreateInstance");
    VkApplicationInfo app = {.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO, .apiVersion = VK_MAKE_API_VERSION(0, 1, 3, 0)};
    VkInstanceCreateInfo info = {.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &app};
    VkInstance in;
    if (!create || create(&info, NULL, &in) != VK_SUCCESS) return 0;
    PFN_vkEnumeratePhysicalDevices devices = (PFN_vkEnumeratePhysicalDevices)get(in, "vkEnumeratePhysicalDevices");
    PFN_vkGetPhysicalDeviceProperties props = (PFN_vkGetPhysicalDeviceProperties)get(in, "vkGetPhysicalDeviceProperties");
    PFN_vkEnumerateDeviceExtensionProperties ext = (PFN_vkEnumerateDeviceExtensionProperties)get(in, "vkEnumerateDeviceExtensionProperties");
    VkPhysicalDevice d[16];
    uint32_t n = 16;
    int good = 0;
    char calm[VK_MAX_PHYSICAL_DEVICE_NAME_SIZE] = "";
    if (!devices || !props || !ext || devices(in, &n, d) < 0) return 0;
    for (uint32_t i = 0; i < n; i++)
    {
        VkPhysicalDeviceProperties p;
        props(d[i], &p);
        const int own = p.deviceType == VK_PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU;
        if (!own && p.deviceType != VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU) continue;   // software and virtual ones don't count
        if (!usable(ext, d[i], p.apiVersion)) continue;
        good++;
        if (own && !calm[0]) snprintf(calm, sizeof calm, "%s", p.deviceName);
    }
    if (good) printf("vulkan %s\n", good > 1 ? calm : "");
    return good;
}

static int opengl(void)
{
    static const char *real[] = {"i915", "xe", "amdgpu", "radeon", "nouveau", "nvidia"};
    DIR *dir = opendir("/sys/class/drm");
    struct dirent *e;
    int found = 0;
    while (dir && (e = readdir(dir)))
    {
        char path[400], to[400];
        if (strncmp(e->d_name, "renderD", 7)) continue;
        snprintf(path, sizeof path, "/sys/class/drm/%s/device/driver", e->d_name);
        const ssize_t n = readlink(path, to, sizeof to - 1);
        if (n <= 0) continue;
        to[n] = 0;
        const char *name = strrchr(to, '/') ? strrchr(to, '/') + 1 : to;
        for (size_t i = 0; i < sizeof real / sizeof *real; i++) found |= !strcmp(name, real[i]);
    }
    if (dir) closedir(dir);
    return found;
}

int main(void)
{
    if (!vulkan()) puts(opengl() ? "gl" : "none");
    return 0;
}
