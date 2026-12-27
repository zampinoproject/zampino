import os
a = defines["app"]
format = "UDZO"; filesystem = "HFS+"
files = [a]; symlinks = {"Applications": "/Applications"}
icon = os.path.join(a, "Contents/Resources/AppIcon.icns")
background = defines["sfondo"]
window_rect = ((240, 180), (620, 400)); default_view = "icon-view"; show_toolbar = show_status_bar = show_sidebar = show_pathbar = False
icon_size = 112; text_size = 13; icon_locations = {"Zampino.app": (160, 190), "Applications": (460, 190)}
