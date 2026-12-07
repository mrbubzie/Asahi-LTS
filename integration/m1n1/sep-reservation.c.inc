static int dt_set_sep(void)
{
    int aliases = fdt_path_offset(dt, "/aliases");
    int alias_len = 0;
    const char *alias = aliases < 0 ? NULL : fdt_getprop(dt, aliases, "sep", &alias_len);
    if (alias == NULL) {
        printf("FDT: sep alias not found in devtree\n");
        return 0;
    }

    /* FDT insertion moves properties. Copy the bounded alias before reserving memory. */
    char path[256];
    if (alias_len < 2 || alias_len > (int)sizeof(path) || alias[0] != '/' ||
        memchr(alias, '\0', alias_len) != alias + alias_len - 1)
        bail("FDT: invalid sep alias path\n");
    memcpy(path, alias, alias_len);

    u64 dram_base = 0, dram_size = 0;
    if (chip_id == T8140) {
        int chosen = adt_path_offset(adt, "/chosen");
        if (chosen < 0 || ADT_GETPROP(adt, chosen, "dram-base", &dram_base) != sizeof(dram_base))
            bail("ADT: invalid DRAM base for SEP\n");
        if (ADT_GETPROP(adt, chosen, "dram-size", &dram_size) != sizeof(dram_size))
            dram_size = mem_size_actual;
        if (!dram_size || dram_base > UINT64_MAX - dram_size)
            bail("ADT: invalid DRAM extent for SEP\n");
    }

    int anode_mmap = adt_path_offset(adt, "/chosen/memory-map");
    if (anode_mmap < 0)
        bail("ADT: /chosen/memory-map not found \n");

    u64 phys_map[2];
    int ret = ADT_GETPROP_ARRAY(adt, anode_mmap, "SEPFW", phys_map);
    if (ret != (int)sizeof(phys_map) || !phys_map[0] || !phys_map[1] ||
        phys_map[0] > UINT64_MAX - phys_map[1] ||
        (chip_id == T8140 && (phys_map[0] < dram_base || phys_map[0] > dram_base + dram_size ||
                              phys_map[1] > dram_base + dram_size - phys_map[0])))
        bail("ADT: could not get sepfw memory\n");

    const char *node_name = "sep-firmware";
    int mem_node =
        dt_get_or_add_reserved_mem(node_name, "apple,asc-mem", false, phys_map[0], phys_map[1]);
    if (mem_node < 0)
        bail("FDT: failed to reserve sepfw");

    uint32_t mem_phandle = fdt_get_phandle(dt, mem_node);
    ret = dt_device_add_mem_region(path, mem_phandle, "sepfw");
    if (ret < 0)
        bail("FDT: failed to add sepfw region");

    int anode_manifest = adt_path_offset(adt, "/chosen/boot-object-manifests");
    if (anode_manifest < 0) {
        printf("ADT: no SEP boot-object manifests\n");
        return 0;
    }

    const char *adt_names[] = {"lpol", "ibot"};
    const char *dt_names[] = {"local-policy-manifest", "iboot-manifest"};
    for (size_t i = 0; i < ARRAY_SIZE(adt_names); i++) {
        ret = ADT_GETPROP_ARRAY(adt, anode_manifest, adt_names[i], phys_map);
        if (ret != (int)sizeof(phys_map) || !phys_map[0] || !phys_map[1] ||
            phys_map[1] > (u64)dt_bufsize || phys_map[0] > UINT64_MAX - phys_map[1] ||
            (chip_id == T8140 && (phys_map[0] < dram_base || phys_map[0] > dram_base + dram_size ||
                                  phys_map[1] > dram_base + dram_size - phys_map[0]))) {
            printf("ADT: no usable SEP %s manifest\n", adt_names[i]);
            continue;
        }
        int node = fdt_path_offset(dt, path);
        if (node < 0 || fdt_setprop(dt, node, dt_names[i], (void *)phys_map[0], phys_map[1]))
            printf("FDT: could not publish SEP %s manifest\n", adt_names[i]);
    }

    return 0;
}
