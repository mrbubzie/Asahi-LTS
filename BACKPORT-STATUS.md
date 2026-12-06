# Touch ID compatibility repair — iteration 1

This is a compile-test candidate, not an installable or hardware-qualified Touch ID release.

Changes: explicit atomic constructor types (35), EMSGSIZE conversion, KBox allocation error conversion, legacy AES key expansion, SKS method visibility, absent initial snapshot identity, rustfmt component and updated patch checksum.

Remaining blockers: the original driver patch lacks keybag_identity.rs (including SnapshotIdentity) and sks_init_endpoint. Recover the matching source and related SKS/keybag changes from Aurora compose revision 42ae234 (see TOUCHID.md). Do not substitute permissive identity checks or skip endpoint initialization. Network access to the raw source was unavailable during this repair. No full ARM64 build was performed; AES and errno API adaptations still require compilation confirmation.

Validation: git apply --numstat, bash -n PKGBUILD, eight existing userspace unit tests. Run Touch ID compile check workflow and collect logs. Do not install or enable xART writes with this candidate.
