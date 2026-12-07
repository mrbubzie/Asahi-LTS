# Touch ID compatibility repair — iteration 1

This is a compile-test candidate, not an installable or hardware-qualified Touch ID release.

Changes: explicit atomic constructor types (35), EMSGSIZE conversion, KBox allocation error conversion, legacy AES key expansion, SKS method visibility, absent initial snapshot identity, rustfmt component and updated patch checksum.

Remaining blockers: the original driver patch lacks keybag_identity.rs (including SnapshotIdentity) and sks_init_endpoint. Recover the matching source and related SKS/keybag changes from Aurora compose revision 42ae234 (see TOUCHID.md). Do not substitute permissive identity checks or skip endpoint initialization. Network access to the raw source was unavailable during this repair. No full ARM64 build was performed; AES and errno API adaptations still require compilation confirmation.

Validation: git apply --numstat, bash -n PKGBUILD, eight existing userspace unit tests. Run Touch ID compile check workflow and collect logs. Do not install or enable xART writes with this candidate.

## Repair v2
Recovered keybag_identity.rs, keybag persistence and SKS endpoint initialization from supplied soc.zip. Restored header V2 support, SET_ENV and identity-bound snapshot logic. This is a targeted merge, not a full synchronization with Aurora. Patch syntax and PKGBUILD syntax checked; no kernel compilation or hardware test performed. Keep xART writes disabled until validated.

## Repair v3
Replaced all five remaining native C-string literals with the Linux 6.18 kernel c_str! macro and imported it in keybag.rs. Updated PKGBUILD checksum. Based on the 16:53 UTC compile log; no ARM64 compile or hardware validation performed.

## Runtime revision 5
Explicit final module linker output section merges C and Rust __param inputs without removing records. Build checks one section and all ten parameter names, plus the J413 SEP alias. Existing warm-attach device-tree logic remains unchanged. Missing live manifests remain unresolved; inspect active DT alias and bootloader handoff before enabling writes. No hardware test performed.

## 6.18.67 update
Official kernel.org SHA-256 pinned. Existing 6.18.66 downstream patch retained, with strict application check on the new base. Revision 5 linker fix retained; package release reset to 1. New-base patch application and ARM64 runtime remain untested. Userspace recipes unchanged.

Revision 2: port T8112 zero-offset DMA window from supplied Aurora profile.rs; other platforms unchanged. Runtime and ARM64 compilation pending.

## Revision 3
Diagnostic-only SEP transport instrumentation: log FIFO control status at RX enable and before/after TX, plus warm registration return status. No protocol or lifecycle replacement; no additional registration, no xART changes. Full compile and hardware testing pending.

## 6.18.67 revision 5 candidate
Snapshot comparison 201be96df5654336bdcbe1da2103f193d7a0b940 to 8e06d4a23baec51dc8744fe91d4f13398814a299. Selected changes apply cleanly to files reconstructed from the existing Asahi patch: drivers/gpu/drm/apple/parser.c, drivers/gpu/drm/apple/dcp.c, drivers/gpu/drm/apple/afk.c. No full source build or hardware test; not a complete security audit. Parser allocation uses kcalloc for 6.18 compatibility if included. Other WIP changes excluded pending review.

## 6.18.67 revision 6 candidate
Added upstream dpavservep.c EDID bounds, response layout/length/return-code and timeout fixes; audio.c descriptor limit; iomfb.c EDID property cleanup. All three apply cleanly against reconstructed downstream 6.18.66 new-file contents. Generic UCSI race and debugfs bounds patches are in backport-review/ for review only, not applied by PKGBUILD: exact 6.18.67 generic source unavailable, so applicability and duplicate status are unknown. No full compile or hardware test. Existing revision 5 patches retained.

## Revision 7 compile repair
Removed only the AFK firmware 14.7 reply hunk: the LTS driver lacks DCP_FIRMWARE_V_14_7 and corresponding firmware support. Retained all other revision 6 changes; UCSI remains review-only. Full compile and hardware validation pending.

## Revision 8 compile repair
Added the missing PIO DMA teardown helper before its callers, using the existing LTS unbind cleanup semantics (including clearing iommu_dom). Retained all revision 7 fixes. DCP patch application checked against reconstructed downstream source; full compilation and hardware testing pending.
