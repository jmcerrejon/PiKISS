#!/bin/bash
#
# Description : OpenMSX emulator
# Author      : Jose Cerrejon Gonzalez (ulysess@gmail_dot._com)
# Version     : 1.6.0 (20/Dec/26)
# Tested      : Raspberry 5
#
# shellcheck disable=SC1091
. ../helper.sh || . ./scripts/helper.sh || . ../helper.sh || wget -q 'https://github.com/jmcerrejon/PiKISS/raw/master/scripts/helper.sh'
check_board || { echo "Missing file helper.sh. I've tried to download it for you. Try to run the script again." && exit 1; }
clear

readonly INSTALL_DIR="$HOME/games"
readonly PACKAGES=(libglew2.2 libsdl2-ttf-2.0-0)
readonly PACKAGES_DEV=(libsdl2-dev libsdl2-ttf-dev libglew-dev libao-dev libogg-dev libtheora-dev libxml2-dev libvorbis-dev tcl-dev g++-4.8)
readonly SOURCE_CODE_URL="https://github.com/openMSX/openMSX/releases/download/RELEASE_22_0/openmsx-22.0.tar.gz"
readonly PKG_AARCH64_URL="https://raw.githubusercontent.com/jmcerrejon/pikiss-bin/main/emulators/openmsx_22.0_arm64.deb"
readonly RELEASE_NOTES_URL="https://raw.githubusercontent.com/openMSX/openMSX/RELEASE_22_0/doc/release-notes.txt"
readonly SETTINGS_URL="https://raw.githubusercontent.com/jmcerrejon/PiKISS/master/res/settings.xml"
readonly ROM_GAME_URL="http://www.retroworks.es/upload/Mutants%20from%20the%20deep.zip"
readonly SYSTEMROMS_URL="http://www.msxarchive.nl/pub/msx/emulator/openMSX/systemroms.zip"
readonly SYSTEMROMS="$HOME/.openMSX/share/systemroms"
readonly PACKAGE_NAME="openmsx"

runme() {
    echo
    if [[ -f "$HOME/.openMSX/share/software/Mutants from the deep.rom" ]]; then
        read -p "Do you want to play Mutants from the Deep now? [y/n] " option
        case "$option" in
        y*) openmsx "$HOME/.openMSX/share/software/Mutants from the deep.rom" ;;
        esac
    fi
}

uninstall() {
    read -p "Do you want to uninstall OpenMSX (y/N)? " response
    if [[ $response =~ [Yy] ]]; then
        sudo apt remove -y "$PACKAGE_NAME"
        rm -rf "$HOME"/.openMSX
        if dpkg-query -W -f='${Status}' "$PACKAGE_NAME" 2>/dev/null | grep -q "install ok installed"; then
            echo -e "I hate when this happens. I could not uninstall OpenMSX. Try to uninstall it manually."
        else
            echo -e "\nSuccessfully uninstalled."
        fi
    fi
    exit_message
}

if dpkg-query -W -f='${Status}' "$PACKAGE_NAME" 2>/dev/null | grep -q "install ok installed"; then
    echo -e "OpenMSX already installed.\n"
    uninstall
    exit 1
fi

compile() {
    install_packages_if_missing "${PACKAGES_DEV[@]}"
    echo "Downloading and compiling OpenMSX, estimated time ~57 minutes on RPi 4, so be patience..."
    mkdir -p "$HOME/sc" && cd "$_" || exit 1
    download_and_extract "$SOURCE_CODE_URL" "$HOME/sc"
    cd openmsx* || exit 1
    ./configure
    make_with_all_cores
    make_install_compiled_app
    read -p "Do you want to install some extras (system ROMs,...) (y/N)? " response
    if [[ $response =~ [Yy] ]]; then
        postinstall
    fi
}

download_game() {
    echo -e "\nDownloading game..."
    download_and_extract "$ROM_GAME_URL" "$HOME/.openMSX/share/software"
}

postinstall() {
    echo -e "\nInstalling ROM BiOS for maximum compatibility..."
    download_and_extract "$SYSTEMROMS_URL" "$SYSTEMROMS/.openMSX"
    wget -q "$SETTINGS_URL" "$HOME"/.openMSX/share/settings.xml

    download_game
    runme
}

install() {
    if ! is_userspace_64_bits; then
        echo "OpenMSX packages are available only for 64-bit systems."
        exit 1
    fi
    install_packages_if_missing "${PACKAGES[@]}"
    download_and_install "$PKG_AARCH64_URL"
    postinstall
    exit_message
}

install_script_message
echo "
OpenMSX
=======

· More Info: http://openmsx.org/ | $RELEASE_NOTES_URL
· Tweaked settings.
· Extra: System ROMs.
· Game included (Thanks to @Locomalito): Terror From The Deep.
· Get more games at https://www.msxdev.org/
· Install path: $INSTALL_DIR/openmsx
"

install
