# bokahilla
E-book manager and converter service

## Setup

- Copy `config.env-example` into `config.env` and replace credentials
- Modify `ROUTES` and `KNOWN_FOLDERS` in `mailpoll.py` to include emails and directory locations 
- Move contents to `/opt/books` (with the exception of the service files)
- Move the service files to `/etc/systemd/system/`
- Run `setup.sh`
- Run `set_permissions.sh` and run it again after any changes just to make sure the permissions are reset to a usable state
- Run `restart_systemctl.sh`
