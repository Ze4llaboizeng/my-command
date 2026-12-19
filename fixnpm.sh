#!/bin/bash

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

echo ""
echo -e "${CYAN}${BOLD}=======================================${NC}"
echo -e "${CYAN}${BOLD}     SillyTavern - Fix Script          ${NC}"
echo -e "${CYAN}${BOLD}=======================================${NC}"
echo ""
echo -e "  เลือกปัญหาที่พบ:"
echo ""
echo -e "  ${YELLOW}[1]${NC} ERR_MODULE_NOT_FOUND / npm ENOTEMPTY"
echo -e "        (ติดตั้ง node_modules ใหม่)"
echo ""
echo -e "  ${YELLOW}[2]${NC} Node.js / npm มีปัญหา"
echo -e "        (libcrypto.so หาย, npm path not found, command not found)"
echo ""
echo -e "  ${YELLOW}[3]${NC} Error webpack compilation error"
echo -e "        (ไฟล์แคชพัง, Cannot read properties of undefined)"
echo ""
echo -e "  ${YELLOW}[0]${NC} ออก"
echo ""
if ! read -r -p "  เลือก (0/1/2/3): " CHOICE < /dev/tty; then
    echo -e "${RED}❌ ต้องเปิดใช้งานสคริปต์จาก Terminal${NC}"
    exit 1
fi
echo ""

# ─────────────────────────────────────────────
#  Helper functions
# ─────────────────────────────────────────────

goto_sillytavern() {
    echo -e "${YELLOW}[•] เข้าโฟลเดอร์ SillyTavern...${NC}"
    cd ~/SillyTavern || {
        echo -e "${RED}❌ ไม่พบโฟลเดอร์ ~/SillyTavern${NC}"
        exit 1
    }
    echo -e "${GREEN}✅ $(pwd)${NC}"
    echo ""
}

check_node() {
    NODE_VERSION=$(node -v 2>/dev/null) && [ -n "$NODE_VERSION" ]
}

check_npm() {
    NPM_VERSION=$(npm -v 2>/dev/null) && [ -n "$NPM_VERSION" ]
}

package_installed() {
    [ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null)" = installed ]
}

# Keep package prompts attached to the terminal, including curl | bash.
pm_run() {
    "$@" < /dev/tty
}

check_node_modules() {
    # ตรวจเฉพาะโครงสร้างโฟลเดอร์
    [ -d ~/SillyTavern/node_modules/.bin ]
}

# ─────────────────────────────────────────────
#  Diagnose — ตรวจหาปัญหาทั้งหมด
# ─────────────────────────────────────────────

run_diagnosis() {
    echo -e "${CYAN}${BOLD}--- ตรวจสอบ Node.js, npm และ node_modules ---${NC}"
    echo ""

    NEED_FIX_NPM=0
    NEED_FIX_MODULES=0

    # ตรวจ Node.js ก่อน เพราะ npm ต้องใช้ Node.js
    echo -e "${YELLOW}[•] ตรวจสอบ Node.js...${NC}"
    if check_node; then
        echo -e "${GREEN}  ✅ Node.js $NODE_VERSION — พร้อมใช้งาน${NC}"
        echo -e "${YELLOW}[•] ตรวจสอบ npm...${NC}"
        if check_npm; then
            echo -e "${GREEN}  ✅ npm $NPM_VERSION — พร้อมใช้งาน${NC}"
        else
            NEED_FIX_NPM=1
            echo -e "${RED}  ❌ npm: ใช้งานไม่ได้ [ต้องแก้]${NC}"
            npm -v 2>&1 || :
        fi
    else
        NEED_FIX_NPM=1
        echo -e "${RED}  ❌ Node.js: ใช้งานไม่ได้ [ต้องแก้ก่อน npm]${NC}"
        node -v 2>&1 || :
        echo -e "${YELLOW}  → ข้ามการตรวจ npm จนกว่า Node.js จะทำงานได้${NC}"
    fi
    echo ""

    # ── node_modules ──
    echo -e "${YELLOW}[•] ตรวจสอบ node_modules (~/SillyTavern)...${NC}"
    if [ "$CHOICE" = 1 ]; then
        NEED_FIX_MODULES=1
        echo -e "${YELLOW}  → ติดตั้ง dependencies ใหม่ตามตัวเลือกที่ 1${NC}"
    elif check_node_modules; then
        echo -e "${GREEN}  ✅ พบโฟลเดอร์ node_modules และ .bin${NC}"
    else
        NEED_FIX_MODULES=1
        echo -e "${RED}  ❌ ไม่พบโฟลเดอร์ node_modules หรือ .bin  [ต้องแก้]${NC}"
    fi
    echo ""

    # ── สรุปแผน ──
    echo -e "${CYAN}${BOLD}--- สรุปแผนการแก้ไข ---${NC}"
    echo ""
    if [ $NEED_FIX_NPM -eq 0 ] && [ $NEED_FIX_MODULES -eq 0 ]; then
        echo -e "${GREEN}  ✅ ผ่านการตรวจ Node.js, npm และโฟลเดอร์เบื้องต้น${NC}"
        echo ""
        return 0
    fi

    STEP=1
    [ $NEED_FIX_NPM -eq 1 ]     && echo -e "  ${YELLOW}ขั้นที่ $((STEP++))${NC} — แก้ Node.js / OpenSSL / npm ตามผลตรวจ"
    [ $NEED_FIX_MODULES -eq 1 ] && echo -e "  ${YELLOW}ขั้นที่ $((STEP++))${NC} — แก้ node_modules (ลบแล้วติดตั้งใหม่)"
    echo ""
    echo -e "${CYAN}  → จะดำเนินการตามแผน โดยขออนุญาตก่อนอัปเดตระบบ${NC}"
    echo ""
    echo -e "${CYAN}──────────────────────────────────────────${NC}"
    echo ""
}

# ─────────────────────────────────────────────
#  Fix npm
# ─────────────────────────────────────────────

fix_npm() {
    local answer
    echo -e "${CYAN}${BOLD}[แก้ไข] Node.js / OpenSSL / npm${NC}"
    echo ""

    if ! command -v pkg >/dev/null 2>&1 ||
       ! command -v apt >/dev/null 2>&1 ||
       ! command -v dpkg-query >/dev/null 2>&1; then
        echo -e "${RED}❌ ต้องใช้ Termux ที่จัดการแพ็กเกจด้วย APT${NC}"
        return 1
    fi

    echo -e "${YELLOW}[1/4] อัปเดตแพ็กเกจทั้งหมดและ OpenSSL${NC}"
    echo "  การอัปเดตทั้งระบบอาจใช้พื้นที่และอินเทอร์เน็ตเพิ่มเติม"
    if ! read -r -p "  ดำเนินการต่อหรือไม่? (y/N): " answer < /dev/tty; then
        return 1
    fi
    case "$answer" in
        y|Y|yes|YES) ;;
        *) echo "ยกเลิกการซ่อม"; return 1 ;;
    esac

    if ! pm_run pkg update -y ||
       ! pm_run pkg upgrade -y ||
       ! pm_run pkg install openssl -y; then
        echo -e "${RED}❌ อัปเดตแพ็กเกจหรือ OpenSSL ไม่สำเร็จ — แคปหน้าจอส่งให้ทีมช่วยเหลือ${NC}"
        return 1
    fi
    hash -r
    if ! openssl version; then
        echo -e "${RED}❌ OpenSSL ยังใช้งานไม่ได้ — หยุดการซ่อม${NC}"
        return 1
    fi

    echo -e "${YELLOW}[2/4] ตรวจสอบ Node.js หลังอัปเดต...${NC}"
    if ! check_node; then
        node -v 2>&1 || :
        if package_installed nodejs-lts; then
            echo "  ติดตั้ง Node.js LTS ที่มีอยู่ใหม่"
            if ! pm_run apt install --reinstall nodejs-lts -y; then
                echo -e "${RED}❌ ติดตั้ง Node.js LTS ใหม่ไม่สำเร็จ${NC}"
                return 1
            fi
        else
            echo "  Node.js ยังใช้งานไม่ได้ จะลองติดตั้ง Node.js LTS"
            if package_installed nodejs || package_installed nodejs-current; then
                echo "  APT อาจถอน Node.js Current เพื่อเปลี่ยนเป็น LTS"
            fi
            if ! read -r -p "  ติดตั้ง Node.js LTS หรือไม่? (y/N): " answer < /dev/tty; then
                return 1
            fi
            case "$answer" in
                y|Y|yes|YES)
                    if ! pm_run pkg install nodejs-lts -y; then
                        echo -e "${RED}❌ ติดตั้ง Node.js LTS ไม่สำเร็จ — ตรวจสอบข้อความจาก APT${NC}"
                        return 1
                    fi
                    ;;
                *) echo "ยกเลิกการซ่อม Node.js"; return 1 ;;
            esac
        fi
        hash -r
    fi

    if ! check_node; then
        node -v 2>&1 || :
        echo -e "${RED}❌ Node.js ยังใช้งานไม่ได้ — แคปหน้าจอส่งให้ทีมช่วยเหลือ${NC}"
        return 1
    fi
    echo -e "${GREEN}✅ Node.js $NODE_VERSION — พร้อมใช้งาน${NC}"

    echo -e "${YELLOW}[3/4] ตรวจสอบ npm...${NC}"
    if ! check_npm; then
        npm -v 2>&1 || :
        if package_installed npm; then
            if ! pm_run apt install --reinstall npm -y; then
                echo -e "${RED}❌ ติดตั้ง npm ใหม่ไม่สำเร็จ${NC}"
                return 1
            fi
        else
            if ! pm_run pkg install npm -y; then
                echo -e "${RED}❌ ติดตั้ง npm จาก Termux ไม่สำเร็จ — ตรวจสอบ Repository${NC}"
                return 1
            fi
        fi
        hash -r

        # Prefer the packaged npm for this script if a broken PATH entry shadows it.
        if ! check_npm && [ -n "${PREFIX:-}" ] &&
           [ -x "$PREFIX/bin/npm" ] && "$PREFIX/bin/npm" -v >/dev/null 2>&1; then
            export PATH="$PREFIX/bin:$PATH"
            hash -r
            echo "  ใช้ npm จาก Termux สำหรับการรันครั้งนี้ (ไม่แก้ไฟล์ตั้งค่า PATH)"
        fi
    fi

    echo -e "${YELLOW}[4/4] ตรวจสอบผลการซ่อม...${NC}"
    if ! check_node || ! check_npm; then
        node -v 2>&1 || :
        npm -v 2>&1 || :
        echo -e "${RED}❌ Node.js หรือ npm ยังใช้งานไม่ได้ — หยุดก่อนติดตั้ง dependencies${NC}"
        type -a node npm 2>/dev/null || :
        return 1
    fi
    echo -e "${GREEN}✅ Node.js $NODE_VERSION / npm $NPM_VERSION — พร้อมใช้งาน${NC}"
    echo ""
}

# ─────────────────────────────────────────────
#  Fix node_modules
# ─────────────────────────────────────────────

fix_node_modules() {
    echo -e "${CYAN}${BOLD}[แก้ไข] node_modules${NC}"
    echo ""

    echo -e "${YELLOW}[•] ลบ node_modules เก่า...${NC}"
    if ! rm -rf -- ~/SillyTavern/node_modules; then
        echo -e "${RED}❌ ลบ node_modules ไม่สำเร็จ${NC}"
        exit 1
    fi
    echo -e "${GREEN}✅ ลบเรียบร้อย${NC}"
    echo ""

    echo -e "${YELLOW}[•] ติดตั้ง dependencies ใหม่ (npm install)...${NC}"
    npm install
    if [ $? -ne 0 ]; then
        echo -e "${RED}❌ npm install ไม่สำเร็จ — แคปหน้าจอส่งให้ทีมช่วยเหลือ${NC}"
        exit 1
    fi
    echo -e "${GREEN}✅ npm install สำเร็จ${NC}"
    echo ""
}

# ─────────────────────────────────────────────
#  Fix Webpack Cache
# ─────────────────────────────────────────────

fix_webpack() {
    echo -e "${CYAN}${BOLD}[แก้ไข] Webpack Cache Error${NC}"
    echo ""

    echo -e "${YELLOW}[•] ลบโฟลเดอร์แคชของ Webpack...${NC}"
    if ! rm -rf -- ~/SillyTavern/data/_webpack; then
        echo -e "${RED}❌ ลบแคช Webpack ไม่สำเร็จ${NC}"
        return 1
    fi
    echo -e "${GREEN}✅ ลบแคชเรียบร้อย ระบบจะสร้างใหม่เมื่อรันเซิร์ฟเวอร์${NC}"
    echo ""
}

# ─────────────────────────────────────────────
#  Main fix flow
# ─────────────────────────────────────────────

run_fix() {
    goto_sillytavern
    run_diagnosis

    # แก้ npm ก่อนเสมอ (ถ้าจำเป็น)
    if [ $NEED_FIX_NPM -eq 1 ]; then
        fix_npm || exit 1
    fi

    # แก้ node_modules ถัดไป (ถ้าจำเป็น)
    if [ $NEED_FIX_MODULES -eq 1 ]; then
        fix_node_modules
    fi

    echo -e "${CYAN}${BOLD}กำลังรัน SillyTavern...${NC}"
    echo ""
    bash ./start.sh
}

# ─────────────────────────────────────────────
#  Entry point
# ─────────────────────────────────────────────

case "$CHOICE" in
    1|2) run_fix ;;
    3)
        goto_sillytavern
        fix_webpack || exit 1
        echo -e "${GREEN}${BOLD}✅ แก้ไขปัญหา Webpack เรียบร้อยแล้ว — กำลังรัน SillyTavern...${NC}"
        echo ""
        bash ./start.sh
        ;;
    0)   echo -e "${CYAN}ออกจากสคริปต์${NC}"; exit 0 ;;
    *)   echo -e "${RED}❌ ตัวเลือกไม่ถูกต้อง กรุณาเลือก 0, 1, 2 หรือ 3${NC}"; exit 1 ;;
esac
