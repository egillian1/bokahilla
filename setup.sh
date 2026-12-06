sudo apt update && sudo apt install -y curl inotify-tools python3
curl -L https://github.com/geek1011/kepubify/releases/latest/download/kepubify-linux-arm64 \
  -o /tmp/kepubify   # armhf boards: use kepubify-linux-arm instead
sudo install /tmp/kepubify /usr/local/bin/kepubify
curl https://rclone.org/install.sh | sudo bash
sudo rclone config    # create a remote named "dropbox" and authorize it
sudo mkdir -p /opt/books/{inbox,processing,processed,failed}
sudo useradd -r -s /usr/sbin/nologin books
