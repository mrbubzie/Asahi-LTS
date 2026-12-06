#!/usr/bin/env python3
"""Wire the ported Aurora SEP / Touch ID driver into a Linux 6.18 Asahi tree.

Run from the kernel source root after asahi-touchid-driver.patch and
asahi-touchid-core.patch have been applied. Every edit is anchored on exact
text and aborts with a clear message if the anchor is missing, so a drifted
tree fails loudly instead of building something half-wired.
"""
import re
import sys
from pathlib import Path


def fail(msg):
    sys.exit(f"touchid-integrate: {msg}")


def read(path):
    p = Path(path)
    if not p.is_file():
        fail(f"missing file {path}")
    return p.read_text()


def write(path, text):
    Path(path).write_text(text)


# --------------------------------------------------------------------------
# drivers/soc/apple/Kconfig
# --------------------------------------------------------------------------
KCONFIG_SEP = '''config APPLE_SEP_FV_INTERFACE
\tbool

config APPLE_SEP
\ttristate "Apple SEP (Secure Enclave Processor)"
\tdepends on ARCH_APPLE
\tdepends on PM
\tdepends on RUST
\tdepends on RUST_APPLE_MAILBOX
\tdepends on RUST_FW_LOADER_ABSTRACTIONS
\tdepends on HW_RANDOM
\tdepends on TRUSTED_KEYS
\tdepends on CRYPTO
\tdepends on MFD_MACSMC || !MFD_MACSMC
\tselect CRYPTO_HMAC
\tselect CRYPTO_SHA256
\tselect CRYPTO_AES
\tselect CRYPTO_GCM
\tselect CRYPTO_ECDH
\tselect APPLE_SEP_FV_INTERFACE
\thelp
\t  Driver for the Apple SEP (Secure Enclave Processor) on Apple silicon.
\t  It drives the Touch ID fingerprint sensor over a /dev/sep-bio character
\t  device (enrol and match), exposes the SEP hardware RNG, and registers a
\t  SEP-backed trusted key source so keyctl can seal keys to the enclave.

\t  The driver reads the existing machine-wide xART gigalocker directly from
\t  the iBoot system container, locating its .gl extent through read-only,
\t  checksum-validated APFS metadata. It validates the complete store and
\t  both root records before registering with SEP.
\t  Raw APFS xART writes are disabled by default. An explicit xart_writes
\t  opt-in is accepted only when the driver validates narrow physical
\t  extent ownership invariants; this does not prove all macOS-compatible
\t  update behavior. Keep it off until the target machine has been checked.
\t  With writes off the driver still attaches, but refuses Touch ID enrol
\t  and verify: the enclave saves anti-replay state after every match.

\t  Say Y here if you have an Apple silicon Mac.
'''

path = "drivers/soc/apple/Kconfig"
s = read(path)
if "config APPLE_SEP_FV_INTERFACE" not in s:
    m = re.search(r"(?ms)^config APPLE_SEP\n.*?(?=^config |^endmenu|\Z)", s)
    if not m:
        fail("config APPLE_SEP block not found in drivers/soc/apple/Kconfig")
    s = s[: m.start()] + KCONFIG_SEP + "\n" + s[m.end():]

m = re.search(r"(?ms)^config RUST_APPLE_RTKIT\n.*?(?=^config |^endmenu|\Z)", s)
if not m:
    fail("config RUST_APPLE_RTKIT block not found")
blk = m.group(0)
if "select RUST_APPLE_MAILBOX" not in blk:
    if "\tselect APPLE_RTKIT\n" not in blk:
        fail("RUST_APPLE_RTKIT has no 'select APPLE_RTKIT' anchor")
    blk = blk.replace(
        "\tselect APPLE_RTKIT\n", "\tselect APPLE_RTKIT\n\tselect RUST_APPLE_MAILBOX\n", 1
    )
    s = s[: m.start()] + blk + s[m.end():]
if not re.search(r"(?m)^config RUST_APPLE_MAILBOX$", s):
    fail("config RUST_APPLE_MAILBOX is not defined in this tree")
write(path, s)

# --------------------------------------------------------------------------
# drivers/soc/apple/Makefile
# --------------------------------------------------------------------------
MAKEFILE_SEP = """obj-$(CONFIG_APPLE_SEP_FV_INTERFACE) += fv_shim.o

obj-$(CONFIG_APPLE_SEP) += apple-sep.o
apple-sep-y := sep.o hwrng_shim.o store_shim.o bio_shim.o sha_shim.o \\
\t\tcrypto_shim.o sensor_shim.o p256_shim.o trusted_shim.o work_shim.o \\
\t\tpm_shim.o
"""
path = "drivers/soc/apple/Makefile"
s = read(path)
old = "obj-$(CONFIG_APPLE_SEP) += sep.o\n"
if "apple-sep-y" not in s:
    if old not in s:
        fail("'obj-$(CONFIG_APPLE_SEP) += sep.o' not found in drivers/soc/apple/Makefile")
    s = s.replace(old, MAKEFILE_SEP, 1)
    write(path, s)

# --------------------------------------------------------------------------
# Device trees
# --------------------------------------------------------------------------
DT = "arch/arm64/boot/dts/apple/"


def insert_before(path, anchor, text, once_marker=None):
    s = read(path)
    if once_marker and once_marker in s:
        return
    i = s.find(anchor)
    if i < 0:
        fail(f"anchor not found in {path}: {anchor.strip()[:60]!r}")
    write(path, s[:i] + text + s[i:])


def replace_once(path, old, new, once_marker=None):
    s = read(path)
    if once_marker and once_marker in s:
        return
    if old not in s:
        fail(f"anchor not found in {path}: {old.strip()[:60]!r}")
    write(path, s.replace(old, new, 1))


MESA_CHILD = """
\t\t\tmesa: fingerprint@0 {
\t\t\t\tcompatible = "apple,mesa-fingerprint";
\t\t\t\treg = <0>;
\t\t\t\tspi-max-frequency = <8000000>;
\t\t\t\tspi-cpha;
\t\t\t\tstatus = "disabled";
\t\t\t};
"""

# ---- t8112 (M2): spi2 controller, mesa child, pins, SEP DART left to the driver
p = DT + "t8112.dtsi"
insert_before(
    p,
    "\t\tspi3: spi@23510c000 {",
    """\t\tspi2: spi@235108000 {
\t\t\tcompatible = "apple,t8112-spi", "apple,spi";
\t\t\treg = <0x2 0x35108000 0x0 0x4000>;
\t\t\tinterrupt-parent = <&aic>;
\t\t\tinterrupts = <AIC_IRQ 750 IRQ_TYPE_LEVEL_HIGH>;
\t\t\tclocks = <&clkref>;
\t\t\tpinctrl-0 = <&spi2_pins>;
\t\t\tpinctrl-names = "default";
\t\t\tpower-domains = <&ps_spi2>;
\t\t\t#address-cells = <1>;
\t\t\t#size-cells = <0>;
\t\t\tstatus = "disabled";
"""
    + MESA_CHILD
    + """\t\t};

""",
    once_marker="spi2: spi@235108000",
)
insert_before(
    p,
    "\t\t\tspi3_pins: spi3-pins {",
    """\t\t\tspi2_pins: spi2-pins {
\t\t\t\t/* Three signal pads; SPI2 uses the controller's native chip select. */
\t\t\t\tpinmux = <APPLE_PINMUX(64, 1)>,
\t\t\t\t\t<APPLE_PINMUX(65, 1)>,
\t\t\t\t\t<APPLE_PINMUX(66, 1)>;
\t\t\t};

""",
    once_marker="spi2_pins: spi2-pins",
)
replace_once(
    p,
    """\t\tsep_dart: iommu@25d2c0000 {
\t\t\tcompatible = "apple,t8112-dart", "apple,t8110-dart";
\t\t\treg = <0x2 0x5d2c0000 0x0 0x4000>;
\t\t\t#iommu-cells = <1>;
\t\t\tinterrupt-parent = <&aic>;
\t\t\tinterrupts = <AIC_IRQ 282 IRQ_TYPE_LEVEL_HIGH>;
\t\t};
""",
    """\t\t/*
\t\t * iBoot hands over a running SEP. Keep Linux off its DART at boot;
\t\t * apple_sep sets the DMA range and enables it, as on t602x.
\t\t */
\t\tsep_dart: iommu@25d2c0000 {
\t\t\tcompatible = "apple,t8112-dart", "apple,t8110-dart";
\t\t\treg = <0x2 0x5d2c0000 0x0 0x4000>;
\t\t\t#iommu-cells = <1>;
\t\t\tinterrupt-parent = <&aic>;
\t\t\tinterrupts = <AIC_IRQ 282 IRQ_TYPE_LEVEL_HIGH>;
\t\t\tstatus = "disabled";
\t\t};
""",
    once_marker="Keep Linux off its DART at boot",
)

# ---- M2 Air / 15" Air boards
M2_BLOCK = """/*
 * Mesa fingerprint sensor on spi2 (ADT /arm-io/spi2/mesa): power on AP GPIO 178,
 * active high. The data-ready line (GPIO 177) is left out, so the driver polls
 * until its trigger is confirmed. Native chip select only.
 */
&spi2 {
\tstatus = "okay";
};

&mesa {
\tstatus = "okay";
\tenable-gpios = <&pinctrl_ap 178 GPIO_ACTIVE_HIGH>;
\tspi-cs-setup-delay-ns = <20>;
\tspi-cs-hold-delay-ns = <20>;
\t/* Per-device factory data from this Mac's own iBoot system container. */
\tfirmware-name = "apple/mesacal-%s.bin";
};

"""
for board in ("j413", "j415"):
    p = DT + f"t8112-{board}.dts"
    replace_once(
        p,
        "\t\tkeyboard = &keyboard;\n",
        "\t\tkeyboard = &keyboard;\n\t\tsep = &sep;\n",
        once_marker="sep = &sep;",
    )
    insert_before(
        p,
        '#include "isp-imx558-cfg0.dtsi"',
        M2_BLOCK % board,
        once_marker="apple/mesacal-",
    )

# ---- t8103 (M1): spi2 controller, mesa child, pins
p = DT + "t8103.dtsi"
insert_before(
    p,
    "\t\tspi3: spi@23510c000 {",
    """\t\t/*
\t\t * The platform device tree puts the Mesa fingerprint sensor on SPI2.
\t\t * Pads 128-130 (CLK, MOSI, MISO) were read back from hardware; there
\t\t * is no chip-select pin, SPI2 uses the controller's own chip select.
\t\t */
\t\tspi2: spi@235108000 {
\t\t\tcompatible = "apple,t8103-spi", "apple,spi";
\t\t\treg = <0x2 0x35108000 0x0 0x4000>;
\t\t\tinterrupt-parent = <&aic>;
\t\t\tinterrupts = <AIC_IRQ 616 IRQ_TYPE_LEVEL_HIGH>;
\t\t\tclocks = <&clk_120m>;
\t\t\tpinctrl-0 = <&spi2_pins>;
\t\t\tpinctrl-names = "default";
\t\t\tpower-domains = <&ps_spi2>;
\t\t\t#address-cells = <1>;
\t\t\t#size-cells = <0>;
\t\t\tstatus = "disabled";
"""
    + MESA_CHILD
    + """\t\t};

""",
    once_marker="spi2: spi@235108000",
)
insert_before(
    p,
    "\t\t\tspi3_pins: spi3-pins {",
    """\t\t\tspi2_pins: spi2-pins {
\t\t\t\tpinmux = <APPLE_PINMUX(128, 1)>, /* CLK */
\t\t\t\t\t<APPLE_PINMUX(129, 1)>, /* MOSI */
\t\t\t\t\t<APPLE_PINMUX(130, 1)>; /* MISO */
\t\t\t};

""",
    once_marker="spi2_pins: spi2-pins",
)

# ---- M1 boards (cold-boot SEP: m1n1 keys off the sep alias)
M1_SEP = """/*
 * m1n1 keys off the sep alias to add the sepfw region and the boot
 * manifests the driver needs to cold-boot SEPOS.
 */
&sep {
\tstatus = "okay";
};

"""
M1_MESA = """/*
 * Mesa fingerprint sensor on SPI2. Power is AP GPIO 108, active high. The
 * interrupt line is left out on purpose: the driver polls.
 *
 * Do not add cs-gpios. The sensor needs the controller's native chip select,
 * otherwise the SPI core skips the hardware CS timing.
 */
&spi2 {
\tstatus = "okay";
};

&mesa {
\tstatus = "okay";
%s\tenable-gpios = <&pinctrl_ap 108 GPIO_ACTIVE_HIGH>;
\tspi-cs-setup-delay-ns = <20>;
\tspi-cs-hold-delay-ns = <20>;
\t/* Per-device factory data from this Mac's own iBoot system container. */
\tfirmware-name = "apple/mesacal-%s.bin";
};

"""
J293_MODE = """\t/*
\t * This board's sensor answers in SPI mode 2 (CPOL=1, CPHA=0), not the
\t * mode 1 t8103.dtsi describes: in mode 1 it binds, but the enclave then
\t * lists no identities and matching stays off.
\t */
\t/delete-property/ spi-cpha;
\tspi-cpol;
"""

# j313 (M1 MacBook Air)
p = DT + "t8103-j313.dts"
s = read(p)
if "sep = &sep;" not in s:
    m = re.search(r"(?m)^\taliases \{\n", s)
    if not m:
        fail("t8103-j313.dts has no aliases block")
    s = s[: m.end()] + "\t\tsep = &sep;\n" + s[m.end():]
    write(p, s)
insert_before(p, "&i2c1 {", M1_SEP + M1_MESA % ("", "j313"), once_marker="apple/mesacal-")

# j293 (M1 13-inch MacBook Pro)
p = DT + "t8103-j293.dts"
s = read(p)
if "sep = &sep;" not in s:
    m = re.search(r"(?m)^\taliases \{\n", s)
    if not m:
        fail("t8103-j293.dts has no aliases block")
    s = s[: m.end()] + "\t\tsep = &sep;\n" + s[m.end():]
    write(p, s)
insert_before(
    p,
    '#include "isp-imx248.dtsi"',
    M1_SEP + M1_MESA % (J293_MODE, "j293"),
    once_marker="apple/mesacal-",
)

print("touchid-integrate: ok")

# Revision 3: SEP-only transport instrumentation, without changing FIFO writes.
p = 'drivers/soc/apple/mailbox.c'
s = read(p)
# Log the hardware status immediately before and after the existing send.
# Restrict to the SEP mailbox on the target T8112 board.
anchor = 'writeq_relaxed(msg.msg0, mbox->regs + mbox->hw->a2i_send0);'
if s.count(anchor) != 1:
    fail('SEP mailbox send anchor changed')
s = s.replace(anchor, '''if (!strcmp(dev_name(mbox->dev), "25e408000.mbox"))
		dev_info(mbox->dev, "SEP transport: before TX a2i=%#x i2a=%#x\\n",
			 readl(mbox->regs + mbox->hw->a2i_control),
			 readl(mbox->regs + mbox->hw->i2a_control));
	''' + anchor)
anchor = 'mbox->regs + mbox->hw->a2i_send1);'
if s.count(anchor) != 1:
    fail('SEP mailbox send1 anchor changed')
s = s.replace(anchor, anchor + '''
	if (!strcmp(dev_name(mbox->dev), "25e408000.mbox"))
		dev_info(mbox->dev, "SEP transport: after TX a2i=%#x i2a=%#x\\n",
			 readl(mbox->regs + mbox->hw->a2i_control),
			 readl(mbox->regs + mbox->hw->i2a_control));''')
anchor = 'enable_irq(mbox->irq_recv_not_empty);'
if s.count(anchor) != 1:
    fail('SEP mailbox start anchor changed')
s = s.replace(anchor, anchor + '''
	if (!strcmp(dev_name(mbox->dev), "25e408000.mbox"))
		dev_info(mbox->dev, "SEP transport: RX enabled a2i=%#x i2a=%#x full-mask=%#x empty-mask=%#x\\n",
			 readl(mbox->regs + mbox->hw->a2i_control),
			 readl(mbox->regs + mbox->hw->i2a_control),
			 mbox->hw->control_full, mbox->hw->control_empty);''')
write(p, s)
p = 'drivers/soc/apple/sep.rs'
s = read(p)
anchor = 'self.mbox.lock().as_ref().ok_or(EINVAL)?.send(msg, false)?;'
if s.count(anchor) != 1:
    fail('SEP registration send anchor changed')
s = s.replace(anchor, '''dev_info!(self.dev, "attach: sending warm registration iova={:#x} size={:#x}\\n", iova, size);
        let result = self.mbox.lock().as_ref().ok_or(EINVAL)?.send(msg, false);
        if let Err(e) = result {
            dev_err!(self.dev, "attach: mailbox send failed ({:?})\\n", e);
            return Err(e);
        }
        dev_info!(self.dev, "attach: mailbox send returned success; awaiting discovery\\n");''')
write(p, s)
