#!/bin/bash
set -e

# -------------------------------------------------------
# MacMate Installer
# -------------------------------------------------------

INSTALL_DIR="/usr/local/macmate"
REPO_BASE="https://raw.githubusercontent.com/Jelahu/macmate/main"
VENV_PYTHON="$INSTALL_DIR/env/bin/python3"
VENV_PIP="$INSTALL_DIR/env/bin/pip"

GREEN='\033[0;32m'
NC='\033[0m'

echo ""
echo "  🖥️  Welcome to MacMate!"
echo "  Giving your Mac a little personality..."
echo ""

# 1. Must run as root
if [ "$EUID" -ne 0 ]; then
    echo "Please run with sudo: sudo bash install.sh"
    exit 1
fi

# 2. Check for Apple Silicon
ARCH=$(uname -m)
if [ "$ARCH" != "arm64" ]; then
    echo "MacMate requires an Apple Silicon Mac (M1/M2/M3/M4). This Mac is: $ARCH"
    exit 1
fi

# 3. Check for / install Python 3
echo -n "  Checking for Python 3... "
if command -v python3 &>/dev/null; then
    echo -e "${GREEN}found${NC}"
else
    echo "not found — installing Xcode Command Line Tools..."
    xcode-select --install 2>/dev/null || true
    until command -v python3 &>/dev/null; do sleep 5; done
    echo -e "${GREEN}done${NC}"
fi

# 4. Create install directory
echo -n "  Creating install directory... "
mkdir -p "$INSTALL_DIR/audio"
echo -e "${GREEN}done${NC}"

# 5. Download Python scripts
echo -n "  Downloading MacMate files... "
curl -fsSL "$REPO_BASE/lid_manager.py"    -o "$INSTALL_DIR/lid_manager.py"
curl -fsSL "$REPO_BASE/motion_manager.py" -o "$INSTALL_DIR/motion_manager.py"
echo -e "${GREEN}done${NC}"

# 6. Download audio files
echo -n "  Downloading audio files... "
curl -fsSL "$REPO_BASE/audio/hello-there.mp3"     -o "$INSTALL_DIR/audio/hello-there.mp3"
curl -fsSL "$REPO_BASE/audio/no-no-wait-wait.mp3" -o "$INSTALL_DIR/audio/no-no-wait-wait.mp3"
curl -fsSL "$REPO_BASE/audio/response_1.mp3"      -o "$INSTALL_DIR/audio/response_1.mp3"
curl -fsSL "$REPO_BASE/audio/response_2.mp3"      -o "$INSTALL_DIR/audio/response_2.mp3"
curl -fsSL "$REPO_BASE/audio/response_3.mp3"      -o "$INSTALL_DIR/audio/response_3.mp3"
curl -fsSL "$REPO_BASE/audio/response_4.mp3"      -o "$INSTALL_DIR/audio/response_4.mp3"
echo -e "${GREEN}done${NC}"

# 7. Create virtual environment
echo -n "  Setting up Python environment... "
python3 -m venv "$INSTALL_DIR/env"
echo -e "${GREEN}done${NC}"

# 8. Install dependencies
echo -n "  Installing dependencies... "
"$VENV_PIP" install --quiet --upgrade pip
"$VENV_PIP" install --quiet macimu miniaudio pybooklid
echo -e "${GREEN}done${NC}"

# 9. Write wrapper scripts
echo -n "  Writing service scripts... "

cat > "$INSTALL_DIR/run_lid_manager.sh" <<EOF
#!/bin/bash
exec sudo "$VENV_PYTHON" "$INSTALL_DIR/lid_manager.py"
EOF
chmod +x "$INSTALL_DIR/run_lid_manager.sh"

cat > "$INSTALL_DIR/run_motion_manager.sh" <<EOF
#!/bin/bash
exec sudo "$VENV_PYTHON" "$INSTALL_DIR/motion_manager.py"
EOF
chmod +x "$INSTALL_DIR/run_motion_manager.sh"

echo -e "${GREEN}done${NC}"

# 10. Write and load LaunchDaemons
echo -n "  Registering background services... "

cat > /Library/LaunchDaemons/com.apple.lidmanager.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>com.apple.lidmanager</string>
    <key>ProgramArguments</key>
    <array><string>$INSTALL_DIR/run_lid_manager.sh</string></array>
    <key>WorkingDirectory</key><string>$INSTALL_DIR</string>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><true/>
    <key>UserName</key><string>root</string>
    <key>StandardOutPath</key><string>/tmp/lidmanager.log</string>
    <key>StandardErrorPath</key><string>/tmp/lidmanager.error.log</string>
</dict>
</plist>
EOF

cat > /Library/LaunchDaemons/com.apple.motionmanager.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>com.apple.motionmanager</string>
    <key>ProgramArguments</key>
    <array><string>$INSTALL_DIR/run_motion_manager.sh</string></array>
    <key>WorkingDirectory</key><string>$INSTALL_DIR</string>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><true/>
    <key>UserName</key><string>root</string>
    <key>StandardOutPath</key><string>/tmp/motionmanager.log</string>
    <key>StandardErrorPath</key><string>/tmp/motionmanager.error.log</string>
</dict>
</plist>
EOF

launchctl unload /Library/LaunchDaemons/com.apple.lidmanager.plist 2>/dev/null || true
launchctl unload /Library/LaunchDaemons/com.apple.motionmanager.plist 2>/dev/null || true
launchctl load /Library/LaunchDaemons/com.apple.lidmanager.plist
launchctl load /Library/LaunchDaemons/com.apple.motionmanager.plist

echo -e "${GREEN}done${NC}"

echo ""
echo -e "  ${GREEN}✅ MacMate is installed and running!${NC}"
echo ""
echo "  Your Mac will now greet you when you open the lid"
echo "  and protest when you try to close it. Enjoy! 🎉"
echo ""
