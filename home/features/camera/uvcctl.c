#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/usb/IOUSBLib.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { CT, PU };

static const struct control {
  const char *name;
  int unit, selector, size, is_signed;
} controls[] = {
    {"ae_mode", CT, 0x02, 1, 0},
    {"ae_priority", CT, 0x03, 1, 0},
    {"exposure_time", CT, 0x04, 4, 0},
    {"backlight", PU, 0x01, 2, 0},
    {"brightness", PU, 0x02, 2, 1},
    {"contrast", PU, 0x03, 2, 0},
    {"gain", PU, 0x04, 2, 0},
    {"power_line", PU, 0x05, 1, 0},
    {"hue", PU, 0x06, 2, 1},
    {"saturation", PU, 0x07, 2, 0},
    {"sharpness", PU, 0x08, 2, 0},
    {"gamma", PU, 0x09, 2, 0},
    {"wb_temp", PU, 0x0A, 2, 0},
    {"wb_auto", PU, 0x0B, 1, 0},
};
#define NCONTROLS (sizeof controls / sizeof *controls)

enum { SET_CUR = 0x01, GET_CUR = 0x81, GET_MIN = 0x82, GET_MAX = 0x83, GET_DEF = 0x87 };

static IOUSBDeviceInterface **dev;
static int unit_ids[2];

static IOUSBDeviceInterface **open_device(int vid, int pid) {
  CFMutableDictionaryRef match = IOServiceMatching(kIOUSBDeviceClassName);
  CFNumberRef v = CFNumberCreate(NULL, kCFNumberIntType, &vid);
  CFNumberRef p = CFNumberCreate(NULL, kCFNumberIntType, &pid);
  CFDictionarySetValue(match, CFSTR(kUSBVendorID), v);
  CFDictionarySetValue(match, CFSTR(kUSBProductID), p);
  CFRelease(v);
  CFRelease(p);
  io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, match);
  if (!service) return NULL;
  IOCFPlugInInterface **plugin;
  SInt32 score;
  IOUSBDeviceInterface **device = NULL;
  if (IOCreatePlugInInterfaceForService(service, kIOUSBDeviceUserClientTypeID, kIOCFPlugInInterfaceID, &plugin, &score) == KERN_SUCCESS) {
    (*plugin)->QueryInterface(plugin, CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID), (LPVOID *)&device);
    IODestroyPlugInInterface(plugin);
  }
  IOObjectRelease(service);
  return device;
}

static int request(const struct control *c, int code, long *value) {
  unsigned char buf[4] = {0};
  if (code == SET_CUR)
    for (int i = 0; i < c->size; i++) buf[i] = (*value >> (8 * i)) & 0xff;
  IOUSBDevRequest req = {
      .bmRequestType = code == SET_CUR ? 0x21 : 0xA1,
      .bRequest = code,
      .wValue = c->selector << 8,
      .wIndex = unit_ids[c->unit] << 8,
      .wLength = c->size,
      .pData = buf,
  };
  if ((*dev)->DeviceRequest(dev, &req) != kIOReturnSuccess) return -1;
  if (code != SET_CUR) {
    unsigned long raw = 0;
    for (int i = 0; i < c->size; i++) raw |= (unsigned long)buf[i] << (8 * i);
    *value = c->is_signed && c->size == 2 ? (short)raw : (long)raw;
  }
  return 0;
}

static const struct control *find(const char *name) {
  for (size_t i = 0; i < NCONTROLS; i++)
    if (!strcmp(controls[i].name, name)) return &controls[i];
  return NULL;
}

static void print(const struct control *c) {
  static const int codes[] = {GET_CUR, GET_MIN, GET_MAX, GET_DEF};
  long v[4];
  for (int i = 0; i < 4; i++)
    if (request(c, codes[i], &v[i]) < 0) {
      if (i == 0) return;
      v[i] = v[0];
    }
  printf("%-14s %6ld  (min %ld, max %ld, default %ld)\n", c->name, v[0], v[1], v[2], v[3]);
}

int main(int argc, char **argv) {
  int vid, pid;
  if (argc < 3 || sscanf(argv[1], "%x:%x", &vid, &pid) != 2 || sscanf(argv[2], "%d:%d", &unit_ids[CT], &unit_ids[PU]) != 2) {
    fprintf(stderr, "usage: uvcctl VID:PID CT:PU [list | NAME [VALUE|default]]\n");
    return 2;
  }
  if (!(dev = open_device(vid, pid))) {
    fprintf(stderr, "uvcctl: camera %04x:%04x not found\n", vid, pid);
    return 1;
  }
  if (argc == 3 || !strcmp(argv[3], "list")) {
    for (size_t i = 0; i < NCONTROLS; i++) print(&controls[i]);
    return 0;
  }
  const struct control *c = find(argv[3]);
  if (!c) {
    fprintf(stderr, "uvcctl: unknown control %s\n", argv[3]);
    return 2;
  }
  long value;
  if (argc == 4) {
    if (request(c, GET_CUR, &value) < 0) goto unsupported;
    printf("%ld\n", value);
    return 0;
  }
  if (!strcmp(argv[4], "default")) {
    if (request(c, GET_DEF, &value) < 0) goto unsupported;
  } else {
    char *end;
    value = strtol(argv[4], &end, 10);
    if (*end) {
      fprintf(stderr, "uvcctl: %s is not an integer\n", argv[4]);
      return 2;
    }
  }
  if (request(c, SET_CUR, &value) < 0) {
    fprintf(stderr, "uvcctl: camera rejected %s=%ld\n", c->name, value);
    return 1;
  }
  return 0;
unsupported:
  fprintf(stderr, "uvcctl: %s not supported by this camera\n", c->name);
  return 1;
}
