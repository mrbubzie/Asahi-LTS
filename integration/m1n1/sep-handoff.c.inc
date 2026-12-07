    if (adt) {
        int anode = adt_path_offset(adt, "/chosen");
        if (anode >= 0) {
            u32 uuid_len = 0;
            const void *prop = adt_getprop(adt, anode, "apfs-preboot-uuid", &uuid_len);
            if (!prop)
                prop = adt_getprop(adt, anode, "boot-uuid", &uuid_len);

            if (prop && uuid_len > 0) {
                char uuid_str[37];
                if (uuid_len == 16) {
                    const u8 *b = prop;
                    snprintf(uuid_str, sizeof(uuid_str),
                             "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
                             b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                             b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]);
                    if (fdt_setprop(dt, node, "apfs-preboot-uuid", uuid_str, sizeof(uuid_str)) < 0)
                        printf("FDT: warning: couldn't set apfs-preboot-uuid\n");
                    else
                        printf("FDT: apfs-preboot-uuid = '%s'\n", uuid_str);
                } else if (uuid_len == 36 || uuid_len == 37) {
                    char str_buf[37];
                    memcpy(str_buf, prop, 36);
                    str_buf[36] = '\0';
                    if (fdt_setprop(dt, node, "apfs-preboot-uuid", str_buf, sizeof(str_buf)) < 0)
                        printf("FDT: warning: couldn't set apfs-preboot-uuid\n");
                    else
                        printf("FDT: apfs-preboot-uuid = '%s'\n", str_buf);
                }
            }
        }
    }

    /*
     * On M2 (T8112, T602x) and later SoCs, iBoot establishes hardware warm
     * registration of the Secure Enclave (SEP) and Touch ID sensor before
     * handoff. Querying the SEP ASC mailbox in m1n1 desynchronizes this
     * state, causing the SEP firmware to refuse subsequent biometric commands.
     * M1 SoCs (T8103, T600x) rely on cold boot and do not have this restriction.
     */
    bool sep_warm_active = (chip_id != T8103 && chip_id != T6000 &&
                            chip_id != T6001 && chip_id != T6002);

    if (sep_warm_active) {
        printf("SEP: Preserving iBoot warm registration; seeding RNG from ADT\n");
        if (dt_set_rng_seed_adt(node))
            bail("FDT: couldn't set random seed");
    } else if (dt_set_rng_seed_sep(node)) {
        if (dt_set_rng_seed_adt(node))
            bail("FDT: couldn't set random seed");
    }

