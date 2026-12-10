#!/bin/bash
set -euo pipefail
R=$1 W=$2 OUT=$3
for kind in libfprint fprintd; do (
  recipe="$R/userspace/packages/$kind-asahi-lts"
  source "$recipe/PKGBUILD"
  srcdir="$W/$kind-src"
  mkdir -p "$srcdir"; cd "$srcdir"
  git clone --depth 1 --branch "v$pkgver" "$url.git" "$kind"
  opts=()
  if [[ $kind == libfprint ]]; then
    cp "$recipe"/*.patch "$recipe"/*.h .
    prepare; cd "$srcdir"
    export CFLAGS="${CFLAGS:-} -I$srcdir/sep-uapi"
    opts=(-Ddrivers=default -Dintrospection=true -Dgtk-examples=false -Ddoc=false -Dinstalled-tests=false)
    deps='glib2 libgudev libgusb openssl pixman libusb eudev'
  else
    opts=(-Dsystemd=false -Dgtk_doc=false -Dman=false)
    deps='libfprint-asahi-lts dbus glib2 pam polkit elogind'
    sed -i "s/dependency('libsystemd'/dependency('libelogind'/g" fprintd/meson.build
    # Use elogind's compatible headers where upstream uses systemd headers.
    export CFLAGS="${CFLAGS:-} $(pkg-config --cflags libelogind)"
    pkg-config --exists libelogind
  fi
  meson setup build "$kind" --prefix=/usr --libdir=lib "${opts[@]}"
  meson compile -C build
  pkgdir="$W/$kind-pkg"
  meson install -C build --destdir "$pkgdir"
  rm -rf "$pkgdir/usr/lib/systemd" "$pkgdir/lib/systemd"
  # Normalize staged lib64 files to Void's canonical lib directory.
  for prefix in "$pkgdir/usr" "$pkgdir"; do
    if [[ -d "$prefix/lib64" && ! -L "$prefix/lib64" ]]; then
      mkdir -p "$prefix/lib"
      cp -a "$prefix/lib64/." "$prefix/lib/"
      rm -rf "$prefix/lib64"
    fi
  done
  if [[ $kind == fprintd ]]; then
    # D-Bus activation is used instead of systemd activation.
    find "$pkgdir" -name net.reactivated.Fprint.service -exec sed -i '/^SystemdService=/d' {} +
  fi
  xbps-create -A aarch64 -n "$pkgname-${pkgver}_${pkgrel}" -s "Asahi LTS: $kind" -D "$deps" -P "$kind-${pkgver}_${pkgrel}" -C "$kind>=0" "$pkgdir"
  mv "$pkgname-${pkgver}_${pkgrel}.aarch64.xbps" "$OUT/"
  if [[ $kind == libfprint ]]; then
    # Install staged library and headers into disposable build container.
    cp -a "$pkgdir/usr/lib/." /usr/lib/
    cp -a "$pkgdir/usr/include/." /usr/include/
    ldconfig
  fi
); done
