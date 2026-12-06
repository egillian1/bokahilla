#!/usr/bin/env python3
"""Poll an IMAP inbox for EPUB attachments from allowed senders.

Routing (in order of precedence):
1. Subject override: a subject exactly matching a known folder name
   (case-insensitive, Re:/Fwd: prefixes ignored) routes the email's
   attachments to that folder.
2. Sender default: otherwise the sender's mapped staging subfolder.
Empty staging folder = shared root."""

import email, imaplib, pathlib, re, sys, time
from email.header import decode_header

CFG = {}
with open("/opt/books/config.env") as fh:
    for line in fh:
        if "=" in line and not line.strip().startswith("#"):
            k, v = line.strip().split("=", 1)
            v = v.strip().strip('"').strip("'")     # tolerate quoted values
            CFG[k] = v

INBOX = f"{CFG['BOOKS_ROOT']}/inbox"
ALLOWED = {a.strip().lower() for a in CFG["ALLOWED_SENDERS"].split()}

# Sender address (lowercased) -> staging subfolder under inbox/.
# Empty string means the shared root.
ROUTES = {
    "user1@mail.com": "DiscworldPile",
    "user2@mail.com": "AO3Drawer",
}

# Folder names available for subject-line overrides (must match actual
# subfolder names under inbox/, mapped lowercase -> real spelling).
KNOWN_FOLDERS = {
    "shared": "Shared",
    "discworldpile": "DiscworldPile",
    "ao3drawer": "AO3Drawer",
}

PREFIX_RE = re.compile(r"^(re|fw|fwd)(\[\d+\])?:\s*", re.IGNORECASE)


def route_folder(addr):
    return ROUTES.get(addr.lower(), "")


def decode_hdr(raw):
    decoded = decode_header(raw or "")
    return "".join(t.decode(c or "utf-8") if isinstance(t, bytes) else t
                   for t, c in decoded)


def subject_folder(msg):
    """Return a known folder name if the subject names one, else None."""
    subject = decode_hdr(msg.get("Subject")).strip()
    while PREFIX_RE.match(subject):                    # strip Re:/Fwd:/Fw:
        subject = PREFIX_RE.sub("", subject, count=1).strip()
    return KNOWN_FOLDERS.get(subject.lower())          # None if no match


def target_dir(msg, sender):
    sub = subject_folder(msg)
    if sub is None:
        sub = route_folder(sender)
    dest = pathlib.Path(INBOX) / sub if sub else pathlib.Path(INBOX)
    dest.mkdir(parents=True, exist_ok=True)
    return dest


def fetch():
    with imaplib.IMAP4_SSL(CFG["MAIL_HOST"]) as m:
        m.login(CFG["MAIL_USER"], CFG["MAIL_PASS"])
        m.select("INBOX")
        _, data = m.search(None, "UNSEEN")
        for num in data[0].split():
            _, msg_data = m.fetch(num, "(RFC822)")
            msg = email.message_from_bytes(msg_data[0][1])
            sender = email.utils.parseaddr(msg.get("From", ""))[1].lower()
            if sender not in ALLOWED:
                continue
            dest_dir = target_dir(msg, sender)
            for part in msg.walk():
                name = decode_hdr(part.get_filename())
                if name.lower().endswith(".epub"):
                    name = re.sub(r'[|":?<>]', "_", name)   # Kobo-safe names
                    dest = dest_dir / name
                    i = 1
                    while dest.exists():                     # dedupe names
                        dest = dest_dir / f"{dest.stem}-{i}.epub"
                        i += 1
                    dest.write_bytes(part.get_payload(decode=True))
                    print(f"saved {dest}")

            m.store(num, "+FLAGS", "\\Seen")


if __name__ == "__main__":
    while True:
        try:
            fetch()
        except Exception as exc:
            print(f"poll error: {exc}", file=sys.stderr)
        time.sleep(300)