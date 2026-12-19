#!/bin/bash
#
# download_appimages.sh
#
# Downloads the Bitwarden CLI into ~/Applications, which is also linked to
# /Applications. pCloud has no direct download link, so this only says where to
# get it.

cd "$HOME" || exit 1

echo "Making Applications Directory"
mkdir -p Applications

cd "$HOME/Applications" || exit 1

echo
echo "Download Bitwarden CLI"
curl -fsSLo bw.zip "https://bitwarden.com/download/?app=cli&platform=linux"

echo
echo "Extract Bitwarden CLI"
unzip -o bw.zip bw && rm bw.zip && chmod +x bw

# Link Applications directory to /Applications
echo
echo "Creating symbolic link for Applications in /Applications"
sudo ln -sfn "$HOME/Applications" /Applications

if [ ! -x "$HOME/Applications/pcloud.AppImage" ]; then
  echo
  echo "Next: download pCloud from https://www.pcloud.com/how-to-install-pcloud-drive-linux.html"
  echo "Save it as $HOME/Applications/pcloud.AppImage, then run:"
  echo "  chmod +x $HOME/Applications/pcloud.AppImage"
fi
