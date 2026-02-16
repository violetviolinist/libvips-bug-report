#!/usr/bin/env bash
set -e

# Environment
DEPS=/deps
TARGET=/target
CURL="curl --silent --location --retry 3 --retry-max-time 30"

rm -rf ${DEPS} ${TARGET}
mkdir -p ${DEPS} ${TARGET}

# Build flags
export FLAGS="-O2 -fPIC"
export PKG_CONFIG_LIBDIR="${TARGET}/lib/pkgconfig:${TARGET}/lib/x86_64-linux-gnu/pkgconfig"
export PATH="${PATH}:${TARGET}/bin"
export LD_LIBRARY_PATH="${TARGET}/lib:${TARGET}/lib/x86_64-linux-gnu"
export CFLAGS="${FLAGS}"
export CXXFLAGS="${FLAGS}"
export CPPFLAGS="-I${TARGET}/include"
export LDFLAGS="-L${TARGET}/lib -L${TARGET}/lib/x86_64-linux-gnu"
export MAKEFLAGS="-j$(nproc)"

# Dependency versions
VERSION_ZLIB=1.3.1
VERSION_FFI=3.4.7
VERSION_GLIB=2.84.1
VERSION_AOM=3.12.0
VERSION_LIBDE265=1.0.16
VERSION_HEIF=1.20.2
VERSION_EXPAT=2.7.4

# Helper: strip patch version
without_patch() {
  echo "${1%.[[:digit:]]*}"
}

echo "=== Building zlib ${VERSION_ZLIB} ==="
mkdir ${DEPS}/zlib
$CURL https://www.zlib.net/fossils/zlib-${VERSION_ZLIB}.tar.gz | tar xzC ${DEPS}/zlib --strip-components=1
cd ${DEPS}/zlib
./configure --prefix=${TARGET}
make install

echo "=== Building libffi ${VERSION_FFI} ==="
mkdir ${DEPS}/ffi
$CURL https://github.com/libffi/libffi/releases/download/v${VERSION_FFI}/libffi-${VERSION_FFI}.tar.gz | tar xzC ${DEPS}/ffi --strip-components=1
cd ${DEPS}/ffi
./configure --prefix=${TARGET} --enable-shared --disable-static --disable-dependency-tracking
make install-strip

echo "=== Building glib ${VERSION_GLIB} ==="
mkdir ${DEPS}/glib
$CURL https://download.gnome.org/sources/glib/$(without_patch $VERSION_GLIB)/glib-${VERSION_GLIB}.tar.xz | tar xJC ${DEPS}/glib --strip-components=1
cd ${DEPS}/glib
meson setup _build --buildtype=release --prefix=${TARGET} \
  -Dintrospection=disabled -Dnls=disabled -Dlibmount=disabled -Dsysprof=disabled -Dlibelf=disabled \
  -Dtests=false -Dglib_debug=disabled
meson install -C _build

echo "=== Building nasm ==="
mkdir ${DEPS}/nasm
$CURL http://www.nasm.us/pub/nasm/releasebuilds/2.16.01/nasm-2.16.01.tar.xz | tar xJC ${DEPS}/nasm --strip-components=1
cd ${DEPS}/nasm
./configure --prefix=${TARGET}
make && make install

echo "=== Building aom ${VERSION_AOM} ==="
mkdir ${DEPS}/aom
$CURL https://storage.googleapis.com/aom-releases/libaom-${VERSION_AOM}.tar.gz | tar xzC ${DEPS}/aom --strip-components=1
cd ${DEPS}/aom
mkdir aom_build && cd aom_build
cmake -G"Unix Makefiles" \
  -DCMAKE_INSTALL_PREFIX=${TARGET} -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=TRUE -DENABLE_DOCS=0 -DENABLE_TESTS=0 -DENABLE_TESTDATA=0 \
  -DENABLE_TOOLS=0 -DENABLE_EXAMPLES=0 -DCONFIG_PIC=1 -DENABLE_NASM=1 \
  -DCONFIG_AV1_HIGHBITDEPTH=1 \
  ..
make install

echo "=== Building libde265 ${VERSION_LIBDE265} ==="
mkdir ${DEPS}/libde265
$CURL https://github.com/strukturag/libde265/archive/refs/tags/v${VERSION_LIBDE265}.tar.gz | tar xzC ${DEPS}/libde265 --strip-components=1
mkdir ${DEPS}/libde265/build
cd ${DEPS}/libde265/build
cmake -G"Unix Makefiles" \
  -DCMAKE_INSTALL_PREFIX=${TARGET} -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=TRUE -DENABLE_DECODER=ON -DENABLE_ENCODER=OFF \
  ..
make install

echo "=== Building libheif ${VERSION_HEIF} ==="
mkdir ${DEPS}/heif
$CURL https://github.com/strukturag/libheif/releases/download/v${VERSION_HEIF}/libheif-${VERSION_HEIF}.tar.gz | tar xzC ${DEPS}/heif --strip-components=1
cd ${DEPS}/heif
cmake -G"Unix Makefiles" \
  -DCMAKE_INSTALL_PREFIX=${TARGET} -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=TRUE -DENABLE_PLUGIN_LOADING=0 -DWITH_EXAMPLES=0 \
  -DWITH_LIBDE265=1 -DWITH_X265=0 -DWITH_AOM_DECODER=1 -DWITH_AOM_ENCODER=0
make install

echo "=== Installing pdfium (pre-built) ==="
mkdir ${DEPS}/pdfium
cd ${DEPS}/pdfium
$CURL https://github.com/bblanchon/pdfium-binaries/releases/download/chromium%2F6721/pdfium-linux-x64.tgz | tar xz
cp -r include/* ${TARGET}/include/
cp -r lib/* ${TARGET}/lib/

cat > ${TARGET}/lib/pkgconfig/pdfium.pc << EOF
prefix=${TARGET}
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include

Name: pdfium
Description: pdfium
Version: 6721
Requires:
Libs: -L\${libdir} -lpdfium
Cflags: -I\${includedir}
EOF

mkdir ${DEPS}/expat
$CURL https://github.com/libexpat/libexpat/releases/download/R_${VERSION_EXPAT//./_}/expat-${VERSION_EXPAT}.tar.xz | tar xJC ${DEPS}/expat --strip-components=1
cd ${DEPS}/expat
./configure --host=${CHOST} --prefix=${TARGET} --enable-static --disable-shared \
  --disable-dependency-tracking --without-xmlwf --without-docbook --without-getrandom --without-sys-getrandom \
  --without-libbsd --without-examples --without-tests
make install-strip dist_cmake_DATA= nodist_cmake_DATA=

echo "=== Building libvips (latest master) ==="
mkdir ${DEPS}/vips
cd ${DEPS}/vips
git clone --depth 1 https://github.com/libvips/libvips.git .
meson setup _build --buildtype=release --prefix=${TARGET} \
  -Ddeprecated=false -Dexamples=false -Dintrospection=disabled -Dmodules=disabled \
  -Dheif=enabled -Dpdfium=enabled \
  -Dcfitsio=disabled -Dfftw=disabled -Djpeg-xl=disabled -Dhighway=disabled \
  -Dorc=disabled -Dmatio=disabled -Dnifti=disabled -Dopenexr=disabled \
  -Dopenjpeg=disabled -Dopenslide=disabled -Dpoppler=disabled -Dquantizr=disabled \
  -Dppm=false -Danalyze=false -Dradiance=false \
  -Djpeg=disabled -Dtiff=disabled -Dpng=disabled -Dspng=disabled \
  -Dwebp=disabled -Dcgif=disabled -Dimagequant=disabled \
  -Dlcms=disabled -Dexif=disabled -Drsvg=disabled -Dpangocairo=disabled \
  -Darchive=disabled -Dfontconfig=disabled -Dnsgif=false
meson install -C _build

echo ""
echo "=== Build complete ==="
echo "libvips version: $(pkg-config --modversion vips)"
echo "libvips-cpp version: $(pkg-config --modversion vips-cpp)"
echo "libheif version: $(pkg-config --modversion libheif)"
echo "pdfium version: $(pkg-config --modversion pdfium)"
