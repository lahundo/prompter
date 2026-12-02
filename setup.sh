#!/bin/bash

# Configuration
DEST="/opt/lahundo-prompter"
USER="prompter"

if ! $(curl -Is --connect-timeout 3 https://google.com >/dev/null 2>&1)
then
    echo "ERROR: No internet connection available.  Connect and rerun this script."
    exit 1
else
    echo "Internet connection detected.  Updating and installing packages..."
fi

echo "Installing Python libraries..."
sudo apt install -y python3-pygame python3-watchdog python3-flask

echo "Installing GL support for framebuffer access..."
# libgl1 is required: without it SDL's KMSDRM output runs but shows nothing
sudo apt install -y libegl1 libgles2 libgbm1 libgl1 libgl1-mesa-dri

echo "Creating prompter user ($USER)..."
if ! id -u "$USER" >/dev/null 2>&1; then
    sudo useradd --system \
            --no-create-home \
            --home-dir "$DEST" \
            --shell /usr/sbin/nologin \
            "$USER"
fi
sudo usermod -aG video,render,input "$USER"

echo "Installing to $DEST..."
sudo mkdir "$DEST"
sudo cp -r README.md configure_pedals.sh prompter.ini prompter.py requirements.txt scripts templates webconfig.py "$DEST"
sudo chown "$USER" "$DEST"
sudo chmod --recursive +w "$DEST"
cd "$DEST"
sudo pip3 install -r requirements.txt
cd -
echo
echo "*** NOTE: $DEST is writeable by $USER."
echo "    If you are concerned about the security of this, be sure to change it!"
echo

read -rp "Install footpedal support? (y/n) " answer
case "$answer" in
    [yY]|[yY][eE][sS])
        echo "Installing footswitch package..."
        sudo dpkg -i footswitch_1.0.0_arm64.deb
        sudo apt -f -y install
        sudo ./configure_pedals.sh
        ;;
    *)
        echo "Skipping footswitch package."
        ;;
esac

read -rp "Install systemd services to run the prompter at system boot? (y/n) " answer
case "$answer" in
    [yY]|[yY][eE][sS])
        echo "Installing systemd services..."
        sudo cp lahundo-prompter.service lahundo-control-panel.service /etc/systemd/system/
        # Ensure the service path is correct
        sed -i "s@/opt/lahundo-prompter@${DEST}@g" \
          /etc/systemd/system/lahundo-prompter.service \
          /etc/systemd/system/lahundo-control-panel.service
        # Ensure the service name is correct
        sed -i "s/User=prompter/User=$USER/g" \
          /etc/systemd/system/lahundo-prompter.service \
          /etc/systemd/system/lahundo-control-panel.service
        sudo systemctl daemon-reload
        sudo systemctl enable lahundo-prompter.service lahundo-control-panel.service
        sudo systemctl start lahundo-prompter.service lahundo-control-panel.service
        ;;
    *)
        echo "Skipping systemd service installation.  You will have to run the prompter manually."
        ;;
esac

echo "Done!"
