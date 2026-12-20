#!/bin/bash
#
# Description : Amiberry Amiga emulator
# Author      : Jose Cerrejon Gonzalez (ulysess@gmail_dot._com)
# Version     : 1.7.0 (20/Dec/26)
#
# shellcheck source=../helper.sh
. ../helper.sh || . ./scripts/helper.sh || . ../helper.sh || wget -q 'https://github.com/jmcerrejon/PiKISS/raw/master/scripts/helper.sh'
clear
check_board || { echo "Missing file helper.sh. I've tried to download it for you. Try to run the script again." && exit 1; }

readonly INSTALL_DIR="$HOME/Amiberry"
readonly PACKAGES=(curl)
readonly KICK_FILE="https://misapuntesde.com/res/Amiga_roms.zip"
readonly GAME="https://www.emuparadise.me/GameBase%20Amiga/Games/T/Turrican.zip"
readonly AMIBERRY_REPOSITORY_URL="https://packages.amiberry.com/install.sh"
readonly BINARY_EXEC_PATH="/usr/bin/amiberry"
readonly AMIBERRY_KEYRING="/usr/share/keyrings/amiberry-archive-keyring.gpg"
readonly AMIBERRY_SOURCES="/etc/apt/sources.list.d/amiberry.sources"
readonly AMIBERRY_LIST="/etc/apt/sources.list.d/amiberry.list"
readonly AMIGAVISION_ARCHIVE_SEARCH_URL="https://archive.org/details/software?query=amigavision+for+emulators&tab=collection"

runme() {
    if [[ ! -f $BINARY_EXEC_PATH ]]; then
        echo -e "\nFile does not exist.\n· Something is wrong.\n· Try to install again."
        exit_message
    fi
    read -p "Press [ENTER] to run..."
    amiberry
    exit_message
}

uninstall() {
    read -p "Do you want to uninstall Amiberry (y/N)? " response
    if [[ $response =~ [Yy] ]]; then
        sudo apt remove -y amiberry
        sudo rm -f "$AMIBERRY_KEYRING" "$AMIBERRY_SOURCES" "$AMIBERRY_LIST"
        sudo apt update
        rm -rf "$INSTALL_DIR"
        if [[ -f $BINARY_EXEC_PATH ]]; then
            echo -e "I hate when this happens. I could not find the directory, Try to uninstall manually. Apologies."
            exit_message
        fi
        echo -e "\nSuccessfully uninstalled."
        exit_message
    fi
    exit_message
}

if [[ -f $BINARY_EXEC_PATH ]]; then
    echo -e "Amiberry already installed.\n"
    uninstall
fi

post_install() {
    echo -e "\nPost install process. Just a moment..."
    downloadROM
    downloadKICK
    echo -e "\n\nDone!. You can play typing amiberry or opening the Menu > Games > Amiberry. Go to Storage > Floppy drives, load the Turrican disk image and press Start.\n"
    runme
}

downloadKICK() {
    echo -e "\nCopying Rickstarts ROMs...\n"
    download_and_extract "$KICK_FILE" "$INSTALL_DIR/roms"
    mv "$INSTALL_DIR"/roms/kick13.rom "$INSTALL_DIR"/roms/kick.rom
}

downloadROM() {
    download_and_extract "$GAME" "$INSTALL_DIR/floppies"
}

install() {
    install_packages_if_missing "${PACKAGES[@]}"
    curl -fsSL "$AMIBERRY_REPOSITORY_URL" | sudo sh
    sudo apt install -y amiberry
    post_install
}

install_script_message
echo "
Amiberry for Raspberry Pi
=========================

 · Repository: ${AMIBERRY_REPOSITORY_URL}
 · More Info: https://github.com/BlitterStudio/amiberry
 · AmigaVision Compilation (~8GB) (games, demos...): $AMIGAVISION_ARCHIVE_SEARCH_URL
 · Kickstar ROMs & Turrican included (floppy disk).
 · Installation: apt package
 · HELP: F12 = Menu | Change your input device in the menu | Quickstart and select Disk image.
"
read -p "Press [ENTER] to continue..."

install
