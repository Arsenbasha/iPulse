#ifndef PULSEMAC_BRIDGE_H
#define PULSEMAC_BRIDGE_H

#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <mach/mach.h>
#include <mach/processor_info.h>
#include <mach/mach_host.h>
#include <mach/mach_time.h>
#include <sys/sysctl.h>
#include <sys/mount.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <libproc.h>
#include <sys/proc_info.h>
#include <IOKit/IOKitLib.h>

typedef struct {
    uint64_t total_bytes;
    uint64_t app_bytes;
    uint64_t wired_bytes;
    uint64_t compressed_bytes;
    uint64_t cached_bytes;
    uint64_t free_bytes;
    uint64_t used_bytes;
    uint64_t swap_total_bytes;
    uint64_t swap_used_bytes;
    uint64_t swapins_count;
    uint64_t swapouts_count;
    uint64_t pageins_count;
    uint64_t pageouts_count;
    uint64_t compressions_count;
    uint64_t decompressions_count;
    uint64_t purgeable_bytes;
    int32_t  pressure_level; // 1 = normal, 2 = warn, 4 = critical
} pm_vm_stats_t;

typedef struct {
    uint64_t rx_bytes;
    uint64_t tx_bytes;
    uint64_t rx_packets;
    uint64_t tx_packets;
    uint64_t rx_errors;
    uint64_t tx_errors;
    char primary_iface[32];
    char primary_ip[64];
} pm_net_stats_t;

typedef struct {
    int32_t  pid;
    uint32_t uid;
    uint64_t cpu_mach_ticks;
    uint64_t memory_bytes;
    char     comm[64];
} pm_proc_raw_t;

static inline bool pm_get_cpu_ticks(
    uint32_t *outCount,
    uint64_t *userOut,
    uint64_t *sysOut,
    uint64_t *idleOut,
    uint64_t *niceOut,
    uint32_t maxCores
) {
    natural_t cpuCount = 0;
    processor_info_array_t infoArray = NULL;
    mach_msg_type_number_t infoCount = 0;

    kern_return_t kr = host_processor_info(
        mach_host_self(),
        PROCESSOR_CPU_LOAD_INFO,
        &cpuCount,
        &infoArray,
        &infoCount
    );
    if (kr != KERN_SUCCESS || infoArray == NULL) {
        *outCount = 0;
        return false;
    }

    uint32_t count = (cpuCount < maxCores) ? (uint32_t)cpuCount : maxCores;
    for (uint32_t i = 0; i < count; i++) {
        uint32_t base = i * CPU_STATE_MAX;
        userOut[i] = (uint64_t)(uint32_t)infoArray[base + CPU_STATE_USER];
        sysOut[i]  = (uint64_t)(uint32_t)infoArray[base + CPU_STATE_SYSTEM];
        idleOut[i] = (uint64_t)(uint32_t)infoArray[base + CPU_STATE_IDLE];
        niceOut[i] = (uint64_t)(uint32_t)infoArray[base + CPU_STATE_NICE];
    }

    vm_deallocate(
        mach_task_self(),
        (vm_address_t)infoArray,
        (vm_size_t)(infoCount * sizeof(integer_t))
    );

    *outCount = count;
    return true;
}

static inline bool pm_get_vm_stats(pm_vm_stats_t *out) {
    memset(out, 0, sizeof(pm_vm_stats_t));

    uint64_t memsize = 0;
    size_t len = sizeof(memsize);
    if (sysctlbyname("hw.memsize", &memsize, &len, NULL, 0) == 0) {
        out->total_bytes = memsize;
    }

    vm_size_t pageSize = 16384;
    host_page_size(mach_host_self(), &pageSize);

    vm_statistics64_data_t vmStat;
    mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vmStat, &count) != KERN_SUCCESS) {
        return false;
    }

    uint64_t ps = (uint64_t)pageSize;
    uint64_t internalPages = (uint64_t)vmStat.internal_page_count;
    uint64_t purgeablePages = (uint64_t)vmStat.purgeable_count;
    uint64_t appPages = (internalPages > purgeablePages) ? (internalPages - purgeablePages) : internalPages;
    uint64_t wiredPages = (uint64_t)vmStat.wire_count;
    uint64_t compressedPages = (uint64_t)vmStat.compressor_page_count;
    uint64_t cachedPages = (uint64_t)vmStat.external_page_count + purgeablePages;

    out->app_bytes = appPages * ps;
    out->wired_bytes = wiredPages * ps;
    out->compressed_bytes = compressedPages * ps;
    out->cached_bytes = cachedPages * ps;
    out->purgeable_bytes = purgeablePages * ps;
    out->swapins_count = (uint64_t)vmStat.swapins;
    out->swapouts_count = (uint64_t)vmStat.swapouts;
    out->pageins_count = (uint64_t)vmStat.pageins;
    out->pageouts_count = (uint64_t)vmStat.pageouts;
    out->compressions_count = (uint64_t)vmStat.compressions;
    out->decompressions_count = (uint64_t)vmStat.decompressions;

    uint64_t used = out->app_bytes + out->wired_bytes + out->compressed_bytes;
    if (used > out->total_bytes && out->total_bytes > 0) {
        used = out->total_bytes;
    }
    out->used_bytes = used;
    uint64_t availableTotal = (out->total_bytes > used) ? (out->total_bytes - used) : 0;
    // Clamp cached_bytes to availableTotal so Apps + Wired + Compressed + Cached + PureFree == Total RAM exactly!
    if (out->cached_bytes > availableTotal) {
        out->cached_bytes = availableTotal;
    }
    // free_bytes represents total Available RAM (Cached + Pure Free, matching Activity Monitor), while pure unallocated RAM is availableTotal - cached_bytes
    out->free_bytes = availableTotal;

    struct xsw_usage swapUsage;
    size_t swapLen = sizeof(swapUsage);
    if (sysctlbyname("vm.swapusage", &swapUsage, &swapLen, NULL, 0) == 0) {
        out->swap_total_bytes = swapUsage.xsu_total;
        out->swap_used_bytes  = swapUsage.xsu_used;
    }

    int32_t pressure = 1;
    size_t pLen = sizeof(pressure);
    if (sysctlbyname("kern.memorystatus_vm_pressure_level", &pressure, &pLen, NULL, 0) == 0) {
        out->pressure_level = pressure;
    } else {
        out->pressure_level = 1;
    }

    return true;
}

static inline bool pm_get_net_stats(pm_net_stats_t *out) {
    memset(out, 0, sizeof(pm_net_stats_t));
    snprintf(out->primary_iface, sizeof(out->primary_iface), "Offline");
    snprintf(out->primary_ip, sizeof(out->primary_ip), "—");

    struct ifaddrs *ifap = NULL;
    if (getifaddrs(&ifap) != 0 || ifap == NULL) {
        return false;
    }

    uint64_t bestBytes = 0;

    for (struct ifaddrs *ifa = ifap; ifa != NULL; ifa = ifa->ifa_next) {
        if (ifa->ifa_name == NULL) continue;
        unsigned int flags = ifa->ifa_flags;
        if (!(flags & IFF_UP) || (flags & IFF_LOOPBACK)) continue;

        // Only count physical network interfaces (en*, pdp_ip*) to avoid double counting utun/awdl/llw/bridge
        bool isPhysical = (strncmp(ifa->ifa_name, "en", 2) == 0) ||
                          (strncmp(ifa->ifa_name, "pdp_ip", 6) == 0);
        if (!isPhysical) continue;

        if (ifa->ifa_addr != NULL && ifa->ifa_addr->sa_family == AF_LINK && ifa->ifa_data != NULL) {
            struct if_data *ifd = (struct if_data *)ifa->ifa_data;
            uint64_t ib = (uint64_t)ifd->ifi_ibytes;
            uint64_t ob = (uint64_t)ifd->ifi_obytes;
            out->rx_bytes += ib;
            out->tx_bytes += ob;
            out->rx_packets += (uint64_t)ifd->ifi_ipackets;
            out->tx_packets += (uint64_t)ifd->ifi_opackets;
            out->rx_errors  += (uint64_t)ifd->ifi_ierrors;
            out->tx_errors  += (uint64_t)ifd->ifi_oerrors;

            if ((ib + ob) > bestBytes) {
                bestBytes = ib + ob;
                snprintf(out->primary_iface, sizeof(out->primary_iface), "%s", ifa->ifa_name);
            }
        }
    }

    // Resolve IPv4 for primary_iface (or any active en* with IPv4)
    for (struct ifaddrs *ifa = ifap; ifa != NULL; ifa = ifa->ifa_next) {
        if (ifa->ifa_name == NULL || ifa->ifa_addr == NULL) continue;
        if (!(ifa->ifa_flags & IFF_UP) || (ifa->ifa_flags & IFF_LOOPBACK)) continue;
        if (ifa->ifa_addr->sa_family == AF_INET && strncmp(ifa->ifa_name, "en", 2) == 0) {
            struct sockaddr_in *sin = (struct sockaddr_in *)ifa->ifa_addr;
            char ipBuf[INET_ADDRSTRLEN] = {0};
            if (inet_ntop(AF_INET, &sin->sin_addr, ipBuf, sizeof(ipBuf)) != NULL) {
                if (strcmp(ifa->ifa_name, out->primary_iface) == 0 || strcmp(out->primary_ip, "—") == 0) {
                    snprintf(out->primary_iface, sizeof(out->primary_iface), "%s", ifa->ifa_name);
                    snprintf(out->primary_ip, sizeof(out->primary_ip), "%s", ipBuf);
                }
            }
        }
    }

    freeifaddrs(ifap);
    return true;
}

static inline int pm_sample_processes(pm_proc_raw_t *outArray, int maxProcs, uint64_t *outMachTime) {
    *outMachTime = mach_absolute_time();

    int estCount = proc_listallpids(NULL, 0);
    if (estCount <= 0) return 0;

    int capacity = estCount + 64;
    pid_t *pids = (pid_t *)malloc((size_t)capacity * sizeof(pid_t));
    if (!pids) return 0;

    int bytes = proc_listallpids(pids, capacity * (int)sizeof(pid_t));
    int count = bytes / (int)sizeof(pid_t);
    if (count > capacity) count = capacity;

    int written = 0;
    for (int i = 0; i < count && written < maxProcs; i++) {
        pid_t pid = pids[i];
        if (pid <= 0) continue;

        struct proc_bsdinfo bsd;
        int bsdRet = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsd, PROC_PIDTBSDINFO_SIZE);
        if (bsdRet <= 0) continue;

        uint64_t cpuTicks = 0;
        uint64_t memBytes = 0;
        bool gotStats = false;

        struct rusage_info_v4 ru;
        if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&ru) == 0) {
            cpuTicks = ru.ri_user_time + ru.ri_system_time;
            memBytes = ru.ri_phys_footprint;
            gotStats = true;
        } else {
            struct proc_taskinfo ti;
            if (proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &ti, PROC_PIDTASKINFO_SIZE) == PROC_PIDTASKINFO_SIZE) {
                cpuTicks = ti.pti_total_user + ti.pti_total_system;
                memBytes = ti.pti_resident_size;
                gotStats = true;
            }
        }

        if (!gotStats) continue;

        pm_proc_raw_t *dst = &outArray[written];
        dst->pid = (int32_t)pid;
        dst->uid = bsd.pbi_uid;
        dst->cpu_mach_ticks = cpuTicks;
        dst->memory_bytes = memBytes;

        if (bsd.pbi_name[0] != '\0') {
            snprintf(dst->comm, sizeof(dst->comm), "%s", bsd.pbi_name);
        } else {
            snprintf(dst->comm, sizeof(dst->comm), "%s", bsd.pbi_comm);
        }

        written++;
    }

    free(pids);
    return written;
}

static inline bool pm_resolve_pid_name(int32_t pid, char *outBuf, size_t bufSize) {
    char pathBuf[PROC_PIDPATHINFO_MAXSIZE] = {0};
    if (proc_pidpath(pid, pathBuf, sizeof(pathBuf)) > 0) {
        const char *slash = strrchr(pathBuf, '/');
        snprintf(outBuf, bufSize, "%s", slash ? (slash + 1) : pathBuf);
        return true;
    }
    return false;
}

static inline double pm_get_uptime_seconds(void) {
    struct timeval boottime;
    size_t len = sizeof(boottime);
    int mib[2] = { CTL_KERN, KERN_BOOTTIME };
    if (sysctl(mib, 2, &boottime, &len, NULL, 0) == 0) {
        time_t now;
        time(&now);
        return (double)(now - boottime.tv_sec);
    }
    return 0;
}

#endif
