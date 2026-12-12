#!/system/bin/sh
# Runs once when the module manager removes UKA (at the next boot), just before it
# deletes the module folder. That folder holds the tools, python and the menu link,
# so it needs no cleaning here. This removes what UKA keeps outside of it: its
# settings. The work folders with unpacked firmware belong to the user and are never
# deleted from here (the menu item "Remove UKA" asks about them first).
rm -rf /data/adb/uka
