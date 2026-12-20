#!/bin/bash
#
# Description : Crispy-Doom / UZDoom
# Author      : Jose Cerrejon Gonzalez (ulysess@gmail_dot._com)
# Version     : 2.1.0 (20/Dec/26)
# Tested      : Raspberry Pi 5
#
# shellcheck source=../helper.sh
. ./scripts/helper.sh || . ../helper.sh || wget -q 'https://github.com/jmcerrejon/PiKISS/raw/master/scripts/helper.sh'
clear
check_board || { echo "Missing file helper.sh. I've tried to download it for you. Try to run the script again." && exit 1; }

readonly INSTALL_DIR="$HOME/games"
readonly PACKAGES=(timidity libsdl2-net-2.0-0 libsdl2-net-dev libsdl2-mixer-2.0-0)
readonly PACKAGES_DEV_CRISPY=(build-essential automake git timidity libsdl2-net-2.0-0 libsdl2-net-dev libsdl2-mixer-dev)
readonly PACKAGES_DEV_UZDOOM=(build-essential git cmake ninja-build dpkg-dev pkg-config python3 libbz2-dev libomp-dev libopenal-dev libsdl2-dev libvpx-dev libwebp-dev libpng-dev libbrotli-dev libasound2-dev libjack-jackd2-dev libpulse-dev libpipewire-0.3-dev libsdl3-dev portaudio19-dev libsndfile1-dev libinstpatch-dev ladspa-sdk libglib2.0-dev libdbus-1-dev libsystemd-dev libreadline-dev)
readonly CRISPY_DOOM_PKG_URL="https://misapuntesde.com/rpi_share/crispy_5-8.0_armhf.deb"
readonly CRISPY_DOOM_PKG_64_BITS_URL="https://misapuntesde.com/rpi_share/crispy-doom_7.0.0_arm64.deb"
readonly CRISPY_DOOM_SOURCE="https://github.com/fabiangreffrath/crispy-doom"
readonly UZDOOM_SOURCE="https://github.com/UZDoom/UZDoom"
readonly UZDOOM_PKG_URL="https://github.com/jmcerrejon/pikiss-bin/raw/76ca1030c7d16f481ba4bb26b9b0cfd3657eaeed/games/uzdoom_5.1.0-pre_arm64.deb"
readonly # CHOCOLATE_DOOM="https://misapuntesde.com/rpi_share/chocolate_3-0_armhf.deb" # Future release?
readonly VAR_DATA_NAME="WADS"
DATA_URL="https://misapuntesde.com/rpi_share/wads-shareware.tar.gz"
INPUT=/tmp/doom.$$

removeUnusedLinks() {
    rm -rf "$HOME/.local/share/crispy-doom"
    rm -f ~/.local/share/applications/crispy-hexen.desktop ~/.local/share/applications/crispy-strife.desktop ~/.local/share/applications/crispy-doom.desktop ~/.local/share/applications/crispy-heretic.desktop
    rm -f /usr/local/share/applications/io.github.fabiangreffrath.Doom.desktop /usr/local/share/applications/io.github.fabiangreffrath.Heretic.desktop /usr/local/share/applications/io.github.fabiangreffrath.Setup.desktop
    sudo rm -f /usr/share/applications/io.github.fabiangreffrath.Doom.desktop /usr/share/applications/io.github.fabiangreffrath.Heretic.desktop /usr/share/applications/io.github.fabiangreffrath.Hexen.desktop /usr/share/applications/io.github.fabiangreffrath.Strife.desktop /usr/share/applications/io.github.fabiangreffrath.Setup.desktop
}

remove_files() {
    rm -rf "$INSTALL_DIR"/wads
    sudo rm -rf /usr/bin/doom /usr/bin/heretic
    removeUnusedLinks
}

uninstall_crispy_doom() {
    read -p "Do you want to uninstall Crispy-Doom (y/N)? " response
    if [[ $response =~ [Yy] ]]; then
        sudo apt remove -y crispy*
        remove_files
        if [[ -e /usr/local/bin/crispy-doom ]]; then
            echo -e "I hate when this happens. I could not find the directory, Try to uninstall manually. Apologies."
            exit_message
        fi
        echo -e "\nSuccessfully uninstalled."
        exit_message
    fi
}

uninstall_uzdoom() {
    local RESPONSE

    read -r -p "Do you want to uninstall UZDoom (y/N)? " RESPONSE || {
        echo "Could not read the uninstall response." >&2
        return 1
    }
    if [[ $RESPONSE =~ ^[Yy]$ ]]; then
        if ! sudo apt remove -y uzdoom; then
            echo "UZDoom package removal failed." >&2
            return 1
        fi
        echo "UZDoom uninstalled."
    fi
}

download_data_files() {
    echo -e "\nInstalling data files..."
    if [[ $(extract_path_from_file "$VAR_DATA_NAME") != '' ]]; then
        DATA_URL=$(extract_path_from_file "$VAR_DATA_NAME")
    fi
    download_and_extract "$DATA_URL" "$1"
}

compile_crispy_doom() {
    install_packages_if_missing "${PACKAGES_DEV_CRISPY[@]}"
    mkdir -p "$HOME/sc" && cd "$_" || exit 1
    git clone "$CRISPY_DOOM_SOURCE" crispy-doom && cd "$_" || exit 1
    sudo apt build-dep crispy-doom
    autoreconf -fiv
    ./configure
    make_with_all_cores
    echo -e "\nDone! . Go to $(pwd)/src to run the binaries or type make install to install the app.\n"
    exit_message
}

modify_icons_crispy_doom() {
    local BASE_SHORTCUT_PATH="/usr/share/applications/io.github.fabiangreffrath"
    local DOOM_SHORTCUT_PATH="${BASE_SHORTCUT_PATH}.Doom.desktop"
    local HERETIC_SHORTCUT_PATH="${BASE_SHORTCUT_PATH}.Heretic.desktop"
    local HEXEN_SHORTCUT_PATH="${BASE_SHORTCUT_PATH}.Hexen.desktop"
    local STRIFE_SHORTCUT_PATH="${BASE_SHORTCUT_PATH}.Strife.desktop"

    echo -e "\nGenerating icon..."
    if [[ -e $DOOM_SHORTCUT_PATH ]]; then
        sudo sed -i "s|^Exec=crispy-doom.*|Exec=crispy-doom -iwad ${INSTALL_DIR}/wads/DOOM.WAD|" "$DOOM_SHORTCUT_PATH"
    fi
    if [[ -e $HERETIC_SHORTCUT_PATH ]]; then
        sudo sed -i "s|^Exec=crispy-heretic.*|Exec=crispy-heretic -iwad ${INSTALL_DIR}/wads/HERETIC.WAD|" "$HERETIC_SHORTCUT_PATH"
    fi
    if [[ -e $HEXEN_SHORTCUT_PATH ]]; then
        sudo sed -i "s|^Exec=crispy-hexen.*|Exec=crispy-hexen -iwad ${INSTALL_DIR}/wads/HEXEN.WAD|" "$HEXEN_SHORTCUT_PATH"
    fi
    if [[ -e $STRIFE_SHORTCUT_PATH ]]; then
        sudo sed -i "s|^Exec=crispy-strife.*|Exec=crispy-strife -iwad ${INSTALL_DIR}/wads/STRIFE.WAD|" "$STRIFE_SHORTCUT_PATH"
    fi
}

install_crispy() {
    local DOWNLOAD_URL=$CRISPY_DOOM_PKG_URL

    if command -v crispy-doom &>/dev/null; then
        echo -e "Crispy-Doom already installed!."
        uninstall_crispy_doom
        exit 1
    fi

    if is_userspace_64_bits; then
        DOWNLOAD_URL=$CRISPY_DOOM_PKG_64_BITS_URL
    fi

    install_script_message
    install_packages_if_missing "${PACKAGES[@]}"
    download_and_install "$DOWNLOAD_URL"
    download_data_files "$INSTALL_DIR/wads"
    modify_icons_crispy_doom
    echo -e "\nYou can play typing crispy-doom -iwad <WAD_FILE> or opening the Menu > Games > Crispy links.\nType crispy-{doom,heretic,hexen,strife}-setup for change settings."
    exit_message
}

install_uzdoom() {
    local DATA_DIR="$HOME/.local/share/games/uzdoom"

    if [[ $(dpkg-query -W -f='${db:Status-Status}' uzdoom 2>/dev/null) == installed ]]; then
        uninstall_uzdoom
        return $?
    fi

    if ! is_userspace_64_bits || [[ $(dpkg --print-architecture) != arm64 ]]; then
        echo "UZDoom's prebuilt package requires an arm64 userspace." >&2
        return 1
    fi

    install_script_message
echo "
A continuation of ZDoom and GZDoom, UZDoom enhances the original DOOM engine, providing advanced features like:

· High-Resolution Graphics
· Dynamic lighting
· 3D Floors
· Extensive Modding Support
· Support for modern OpenGL and Vulkan renderers
"
    if ! download_and_install "$UZDOOM_PKG_URL"; then
        echo "UZDoom package installation failed." >&2
        return 1
    fi

    mkdir -p "$DATA_DIR" || {
        echo "Could not create UZDoom data directory: $DATA_DIR" >&2
        return 1
    }
    download_data_files "$DATA_DIR" || {
        echo "Could not install UZDoom data files." >&2
        return 1
    }

    echo "UZDoom needs a compatible IWAD. WAD files must be installed at $DATA_DIR."
    echo "Use your own legally obtained WAD, for example: uzdoom -iwad /path/to/doom.wad"
    echo "The package's desktop entry is available in the Games menu."
    exit_message
}

compile_uzdoom() {
    local SOURCE_DIR="$HOME/sc/UZDoom"
    local BUILD_DIR="$SOURCE_DIR/build"
    local SETTINGS="$SOURCE_DIR/libraries/ZMusic/thirdparty/CMakeLists.txt"
    local PACKAGE FLAG REVISION
    local -a FLAGS=(alsa aufile dbus ipv6 jack ladspa libinstpatch libsndfile network openmp oss pipewire pulseaudio readline sdl3 systemd)
    local -a CMAKE_OPTIONS=()

    if [[ -e "$SOURCE_DIR" || -L "$SOURCE_DIR" ]]; then
        echo "UZDoom source directory already exists: $SOURCE_DIR" >&2
        return 1
    fi
    install_script_message
    install_packages_if_missing "${PACKAGES_DEV_UZDOOM[@]}"
    for PACKAGE in "${PACKAGES_DEV_UZDOOM[@]}"; do
        if ! dpkg-query -W -f='${db:Status-Status}' "$PACKAGE" 2>/dev/null | grep -qx 'installed'; then
            echo "Required package is not installed: $PACKAGE" >&2
            return 1
        fi
    done
    if ! mkdir -p "$HOME/sc" || ! git clone "$UZDOOM_SOURCE" "$SOURCE_DIR"; then
        echo "Could not clone UZDoom." >&2
        return 1
    fi

    for FLAG in "${FLAGS[@]}" native-dls; do
        if [[ $(grep -Fxc "set(enable-$FLAG OFF CACHE BOOL \"\" FORCE)" "$SETTINGS") != 1 ]]; then
            echo "Unexpected upstream ZMusic setting: enable-$FLAG" >&2
            return 1
        fi
    done
    if [[ $(grep -Fxc 'set(osal "cpp11" CACHE STRING "" FORCE)' "$SETTINGS") != 1 ]]; then
        echo "Unexpected upstream ZMusic osal setting." >&2
        return 1
    fi
    for FLAG in "${FLAGS[@]}"; do
        if ! sed -i "s/^set(enable-$FLAG OFF CACHE BOOL \"\" FORCE)$/set(enable-$FLAG ON CACHE BOOL \"\" FORCE)/" "$SETTINGS"; then
            echo "Could not update ZMusic setting: enable-$FLAG" >&2
            return 1
        fi
    done
    if ! sed -i 's/^set(osal "cpp11" CACHE STRING "" FORCE)$/set(osal "glib" CACHE STRING "" FORCE)/' "$SETTINGS" ||
        ! mkdir "$BUILD_DIR"; then
        echo "Could not prepare the UZDoom build." >&2
        return 1
    fi

    if printf '%s\n' '#include <sndfile.h>' \
        'int main(void) { SF_INFO info = {0}; info.samplerate = 44100; info.channels = 1; info.format = SF_FORMAT_OGG | SF_FORMAT_VORBIS; return !sf_format_check(&info); }' |
        cc -x c - -o "$BUILD_DIR/check-sndfile-vorbis" -lsndfile &&
        "$BUILD_DIR/check-sndfile-vorbis"; then
        CMAKE_OPTIONS+=(-DSndFile_WITH_EXTERNAL_LIBS=ON)
    else
        echo "libsndfile Vorbis support was not verified; SF3 support is not assured." >&2
    fi
    if ! cmake -S "$SOURCE_DIR" -B "$BUILD_DIR" -Wno-dev -DCMAKE_BUILD_TYPE=RelWithDebInfo \
        -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DCMAKE_INSTALL_PREFIX=/usr -DSYSTEMINSTALL=ON \
        -DHAVE_VULKAN=ON -Denable-portaudio=ON -G Ninja "${CMAKE_OPTIONS[@]}" ||
        ! cmake --build "$BUILD_DIR" --parallel "$(nproc)"; then
        echo "UZDoom source build failed." >&2
        return 1
    fi

    if ! REVISION=$(git -C "$SOURCE_DIR" rev-parse --short=10 HEAD); then
        echo "Could not determine the UZDoom source revision." >&2
        return 1
    fi
    if ! cat > "$BUILD_DIR/UZDoomCPack.cmake" <<'EOF'
set(CPACK_PACKAGE_NAME "uzdoom")
set(CPACK_PACKAGE_FILE_NAME "uzdoom-local")
set(CPACK_PACKAGE_CONTACT "PiKISS <noreply@localhost>")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "UZDoom game engine")
set(CPACK_PACKAGE_DESCRIPTION "UZDoom game engine")
set(CPACK_CMAKE_GENERATOR "Ninja")
set(CPACK_INSTALL_CMAKE_PROJECTS "${CMAKE_CURRENT_LIST_DIR};UZDoom;ALL;/")
set(CPACK_PACKAGING_INSTALL_PREFIX "/usr")
set(CPACK_DEBIAN_FILE_NAME DEB-DEFAULT)
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_DEBIAN_PACKAGE_DEPENDS "libopenal1")
EOF
    then
        echo "Could not create the UZDoom packaging configuration." >&2
        return 1
    fi
    if ! (cd "$BUILD_DIR" && cpack -G DEB --config UZDoomCPack.cmake -D "CPACK_PACKAGE_VERSION=0+git$REVISION"); then
        echo "UZDoom Debian package creation failed." >&2
        return 1
    fi
    echo "Build and Debian package complete: $BUILD_DIR. UZDoom needs a compatible IWAD."
    echo "WAD files must be installed at $HOME/.local/share/games/uzdoom."
}



menu() {
    while true; do
        dialog --clear \
            --title "[ DOOM'S ENGINE ]" \
            --menu "Select from the list:" 11 100 3 \
            CRISPY_DOOM "(32-bit/64-bit) Engine with Doom,Heretic,Hexen,Strife support" \
            UZDOOM "(arm64) Install the prebuilt UZDoom engine" \
            Exit "Exit" 2>"${INPUT}"

        menuitem=$(<"${INPUT}")

        case $menuitem in
        CRISPY_DOOM) clear && install_crispy ;;
        UZDOOM) clear && install_uzdoom ;;
        Exit) exit ;;
        esac
    done
}

menu
