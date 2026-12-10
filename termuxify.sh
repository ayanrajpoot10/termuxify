#!/usr/bin/env bash
# shellcheck disable=SC2154 # variables are set by get_input's nameref read

readonly VERSION="0.5.0"
readonly AUTHOR="Ayan Rajpoot"
readonly GITHUB="https://github.com/Ayanrajpoot10/termuxify"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1
readonly SCRIPT_DIR

set -euo pipefail
IFS=$'\n\t'

readonly TERMUX_DIR="${HOME}/.termux"
readonly TERMUX_PROPERTIES="${TERMUX_DIR}/termux.properties"
readonly COLORS_PROPERTIES="${TERMUX_DIR}/colors.properties"
readonly CURRENT_THEME_FILE="${TERMUX_DIR}/.current_theme"
readonly CURRENT_FONT_FILE="${TERMUX_DIR}/.current_font"
readonly FAV_THEMES_FILE="${TERMUX_DIR}/.favorite_themes"
readonly FAV_FONTS_FILE="${TERMUX_DIR}/.favorite_fonts"
readonly MOTD_FILE="${PREFIX}/etc/motd"
readonly BACKUP_DIR="${TERMUX_DIR}/backups"
readonly PER_PAGE=25

if [ -d "${PREFIX}/share/termuxify/colors" ]; then
    readonly COLORS_DIR="${PREFIX}/share/termuxify/colors"
    readonly FONTS_DIR="${PREFIX}/share/termuxify/fonts"
else
    readonly COLORS_DIR="${SCRIPT_DIR}/colors"
    readonly FONTS_DIR="${SCRIPT_DIR}/fonts"
fi

declare -A COLOR=(
    [reset]="\033[0m"
    [bold]="\033[1m"
    [dim]="\033[2m"
    [italic]="\033[3m"

    [primary]="\033[38;5;68m"
    [secondary]="\033[38;5;31m"
    [accent]="\033[38;5;75m"
    [text]="\033[38;5;252m"
    [muted]="\033[38;5;244m"

    [success]="\033[38;5;78m"
    [warning]="\033[38;5;221m"
    [error]="\033[38;5;167m"
    [info]="\033[38;5;110m"

    [header]="\033[38;5;32m"
    [border]="\033[38;5;240m"
    [prompt]="\033[38;5;39m"
    [highlight]="\033[38;5;147m"
)

readonly PADDING="   "

show_message() {
    local type=$1
    local msg=$2
    local color="${COLOR[$type]}"

    echo -e "${PADDING}${color}${msg}${COLOR[reset]}"
}

get_input() {
    local msg=$1
    local var_name=$2
    local color="${COLOR[prompt]}"

    printf '%s%s%s%s%s ' "${PADDING}" "${color}" "${COLOR[bold]}" "${msg}" "${COLOR[reset]}"
    # shellcheck disable=SC2229 # nameref read into caller's variable is intentional
    if ! read -r "${var_name}"; then
        echo
        show_warning "Input closed (EOF). Exiting."
        exit 0
    fi
}

get_enter() {
    local msg=$1
    local color="${COLOR[prompt]}"

    printf '%s%s%s%s' "${PADDING}" "${color}" "${COLOR[bold]}" "${msg}"
    if ! read -r; then
        echo
        show_warning "Input closed (EOF). Exiting."
        exit 0
    fi
}

show_success() { show_message success "$1"; }
show_warning() { show_message warning "$1"; }
show_error()   { show_message error "$1";   }
show_info()    { show_message info "$1";    }
show_header()  { show_message header "$1";  }

banner() {
    clear
    echo
    printf '%s%s%s' "${PADDING}" "${COLOR[accent]}" "${COLOR[bold]}"
    printf '%s\n' "╭────────────────────────────────────╮"
    printf '%s\n' "${PADDING}│             TermuXify              │"
    printf '%s' "${PADDING}╰────────────────────────────────────╯"
    printf '%s\n' "${COLOR[reset]}"
    printf '%s%s\n\n' "${PADDING}" "${COLOR[dim]} Terminal customization tool | v${VERSION}${COLOR[reset]}"
}

make_banner() {
    local msg=$1
    local length=${#msg}
    local width=35
    local padding=$(( (width - length) / 2 ))
    local right=$((width - padding - length))
    if [ "$right" -lt 0 ]; then right=0; fi
    echo -e "${PADDING}${COLOR[border]}╭$(printf '─%.0s' $(seq 1 $width))╮"
    echo -e "${PADDING}${COLOR[border]}│${COLOR[header]}$(printf "%*s%s%*s" "$padding" "" "$msg" "$right" "")${COLOR[border]}│"
    echo -e "${PADDING}${COLOR[border]}╰$(printf '─%.0s' $(seq 1 $width))╯${COLOR[reset]}"
}

backup_properties() {
    local files=("${TERMUX_PROPERTIES}" "${COLORS_PROPERTIES}")
    local file
    mkdir -p "${TERMUX_DIR}"
    for file in "${files[@]}"; do
        if [ -f "${file}" ] && [ ! -f "${file}.backup" ]; then
            cp "${file}" "${file}.backup"
        fi
    done
}

update_property() {
    local file="$1"
    local property="$2"
    local value="$3"

    touch "${file}"

    if grep -q "^[#[:space:]]*${property}[[:space:]]*=.*\$" "${file}" 2>/dev/null; then
        sed -i "s@^[#[:space:]]*${property}[[:space:]]*=.*\$@${property}=${value}@" "${file}"
    else
        echo "${property}=${value}" >> "${file}"
    fi
}

get_property() {
    local key="$1"
    local file="${TERMUX_PROPERTIES}"
    local val=""
    if [ -f "${file}" ]; then
        val=$(grep -E "^[[:space:]]*${key}[[:space:]]*=" "${file}" 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d ' \t"\r' || true)
    fi
    echo "${val}"
}

get_current_theme() {
    if [ -f "${CURRENT_THEME_FILE}" ]; then
        cat "${CURRENT_THEME_FILE}"
    else
        echo "default"
    fi
}

get_current_font() {
    if [ -f "${CURRENT_FONT_FILE}" ]; then
        cat "${CURRENT_FONT_FILE}"
    else
        echo "default"
    fi
}

list_dir_files() {
    local dir="$1"
    local pattern="$2"
    local files=()
    local f
    shopt -s nullglob
    for f in "${dir}"/${pattern}; do
        [ -f "${f}" ] && files+=("${f}")
    done
    shopt -u nullglob
    if [ "${#files[@]}" -gt 0 ]; then
        printf '%s\n' "${files[@]}" | sort -f
    fi
}

normalize_name() {
    local n="$1"
    n="$(basename "${n}")"
    n="${n%.*}"
    n="${n//_/ }"
    n="${n//-/ }"
    echo "${n}"
}

is_favorite() {
    local fav_file="$1"
    local name="$2"
    [ -f "${fav_file}" ] && grep -Fxq "${name}" "${fav_file}"
}

toggle_favorite() {
    local fav_file="$1"
    local name="$2"
    touch "${fav_file}"
    if grep -Fxq "${name}" "${fav_file}"; then
        sed -i "/^${name}\$/d" "${fav_file}"
        show_info "Removed ${name} from favorites"
    else
        grep -Fxq "${name}" "${fav_file}" || echo "${name}" >> "${fav_file}"
        show_success "Added ${name} to favorites"
    fi
}

read_items_file() {
    local file="$1"
    local -n arr_ref=$2
    arr_ref=()
    [ -f "${file}" ] || return 0
    local line
    while IFS= read -r line; do
        [ -n "${line}" ] && arr_ref+=("${line}")
    done < "${file}"
}

find_item_by_name() {
    local query="$1"
    shift
    local -a items=("$@")
    local item lname lq
    lq=$(echo "${query}" | tr '[:upper:]' '[:lower:]')
    for item in "${items[@]}"; do
        lname=$(basename "${item%.*}" | tr '[:upper:]' '[:lower:]')
        if [ "${lname}" = "${lq}" ]; then
            echo "${item}"
            return 0
        fi
    done
    for item in "${items[@]}"; do
        lname=$(basename "${item%.*}" | tr '[:upper:]' '[:lower:]')
        case "${lname}" in
            *"${lq}"*) echo "${item}"; return 0 ;;
        esac
    done
    return 1
}

apply_theme_file() {
    local file="$1"
    cp "${file}" "${COLORS_PROPERTIES}"
    basename "${file}" > "${CURRENT_THEME_FILE}"
}

apply_font_file() {
    local file="$1"
    cp "${file}" "${TERMUX_DIR}/font.ttf"
    basename "${file}" > "${CURRENT_FONT_FILE}"
}

reload_if_available() {
    if command -v termux-reload-settings >/dev/null 2>&1; then
        termux-reload-settings 2>/dev/null || true
    fi
}

validate_theme_file() {
    local file="$1"
    [ -s "${file}" ] || return 1
    local key
    for key in background foreground cursor color0 color1 color2 color3 color4 color5 color6 color7 color8 color9 color10 color11 color12 color13 color14 color15; do
        grep -Eq "^[[:space:]]*${key}[[:space:]]*=[[:space:]]*#[0-9A-Fa-f]{6}" "${file}" || return 1
    done
    return 0
}

validate_font_file() {
    local file="$1"
    [ -s "${file}" ] || return 1
    local size
    size=$(stat -c%s "${file}" 2>/dev/null || wc -c < "${file}")
    [ "${size}" -gt 50000 ] || return 1
    local sig
    sig=$(head -c 4 "${file}" | od -An -tx1 2>/dev/null | tr -d ' \n')
    case "${sig}" in
        00010000|4f54544f|74727565|74746366) return 0 ;;
        *) return 1 ;;
    esac
}

get_shell_rc() {
    if [[ ${SHELL} == *"zsh" ]]; then
        echo "${HOME}/.zshrc"
    elif [[ ${SHELL} == *"bash" ]]; then
        echo "${HOME}/.bashrc"
    else
        echo ""
    fi
}

display_selectable_items() {
    local current="${1%.*}"
    # shellcheck disable=SC2124 # "${@: -1}" word-splits into the last arg here
    local fav_file="${@: -1}"
    # items = args 2..n-1
    local k
    local items=()
    for ((k = 2; k < $#; k++)); do
        items+=("${!k}")
    done
    local page=${CURRENT_PAGE:-0}
    local per_page=${PER_PAGE}
    local total=${#items[@]}
    local start=$((page * per_page))
    local end=$(( start + per_page < total ? start + per_page : total ))

    for ((i = start; i < end; i++)); do
        local name
        name=$(basename "${items[$i]%.*}")
        local num=$((i + 1))
        local formatted_num
        if [ $num -lt 100 ]; then
            formatted_num=$(printf "[%02d] " $num)
        else
            formatted_num=$(printf "[%d] " $num)
        fi

        local fav_mark=""
        if is_favorite "${fav_file}" "${name}"; then fav_mark=" ${COLOR[warning]}★${COLOR[reset]}"; fi

        if [[ "${name}" == "${current}" ]]; then
            echo -e "${PADDING}${COLOR[highlight]}${formatted_num} ${name}${fav_mark} ${COLOR[success]}← USED${COLOR[reset]}"
        else
            echo -e "${PADDING}${COLOR[text]}${formatted_num} ${name}${fav_mark}${COLOR[reset]}"
        fi
    done

    local total_pages=$(( (total + per_page - 1) / per_page ))
    [ "$total_pages" -eq 0 ] && total_pages=1
    echo -e "\n${PADDING}${COLOR[muted]}Page $((page + 1))/${total_pages} (${total} items)${COLOR[reset]}"
    echo -e "${PADDING}${COLOR[secondary]}[N] Next [P] Previous [S] Search [F] Favorites${COLOR[reset]}"

    if [[ "default" == "${current}" ]]; then
        echo -e "${PADDING}${COLOR[highlight]}[D] Default ${COLOR[success]}← USED${COLOR[reset]}"
    else
        echo -e "${PADDING}${COLOR[secondary]}[D] Default${COLOR[reset]}"
    fi
}

handle_pagination() {
    local total_pages=$(( ($1 + PER_PAGE - 1) / PER_PAGE ))
    [ "$total_pages" -eq 0 ] && total_pages=1
    case ${choice} in
        [Nn]) ((CURRENT_PAGE = CURRENT_PAGE >= total_pages - 1 ? total_pages - 1 : CURRENT_PAGE + 1)); return 1 ;;
        [Pp]) ((CURRENT_PAGE = CURRENT_PAGE <= 0 ? 0 : CURRENT_PAGE - 1)); return 1 ;;
        *) return 0 ;;
    esac
}

filter_items_search() {
    local query="$1"
    shift
    local -a items=("$@")
    local filtered=()
    local item lname lq
    lq=$(echo "${query}" | tr '[:upper:]' '[:lower:]')
    for item in "${items[@]}"; do
        lname=$(basename "${item%.*}" | tr '[:upper:]' '[:lower:]')
        case "${lname}" in
            *"${lq}"*) filtered+=("${item}") ;;
        esac
    done
    [ "${#filtered[@]}" -gt 0 ] && printf '%s\n' "${filtered[@]}"
    return 0
}

filter_items_favorites() {
    local fav_file="$1"
    shift
    local -a items=("$@")
    local filtered=()
    local item name
    [ -f "${fav_file}" ] || return 0
    for item in "${items[@]}"; do
        name=$(basename "${item%.*}")
        if grep -Fxq "${name}" "${fav_file}" 2>/dev/null; then
            filtered+=("${item}")
        fi
    done
    [ "${#filtered[@]}" -gt 0 ] && printf '%s\n' "${filtered[@]}"
    return 0
}

preview_theme() {
    local file="$1"
    local bg fg cur
    bg=$(grep -E "^[[:space:]]*background[[:space:]]*=" "${file}" 2>/dev/null | head -n1 | cut -d= -f2 | tr -d ' \t\r' || true)
    fg=$(grep -E "^[[:space:]]*foreground[[:space:]]*=" "${file}" 2>/dev/null | head -n1 | cut -d= -f2 | tr -d ' \t\r' || true)
    cur=$(grep -E "^[[:space:]]*cursor[[:space:]]*=" "${file}" 2>/dev/null | head -n1 | cut -d= -f2 | tr -d ' \t\r' || true)
    local esc_bg="" esc_reset="${COLOR[reset]}"
    if [[ "${bg}" =~ ^#[0-9A-Fa-f]{6}$ ]]; then
        local r=$((16#${bg:1:2})) g=$((16#${bg:3:2})) b=$((16#${bg:5:2}))
        esc_bg=$'\033[48;2;'"${r};${g};${b}m"
    fi
    echo -e "${PADDING}${esc_bg}${COLOR[bold]}  $(basename "${file%.properties}") — preview shell $ ls -la # prompt ${COLOR[reset]}"
    if [ -n "${fg}" ]; then echo -e "${PADDING}${esc_bg}${COLOR[dim]} fg=${fg} bg=${bg} cursor=${cur}${esc_reset}"; fi
}

pick_item_loop() {
    # $1=kind (theme|font) $2=title $3=fav_file $4..=items
    local kind="$1"
    local title="$2"
    local fav_file="$3"
    shift 3
    local -a all_items=("$@")
    local -a view_items=("${all_items[@]}")
    local current=""
    if [ "${kind}" = "theme" ]; then current=$(get_current_theme); else current=$(get_current_font); fi
    CURRENT_PAGE=0
    local mode="all"

    while true; do
        clear
        make_banner "${title}"
        if [ "${mode}" = "search" ]; then
            show_warning "Search results (${#view_items[@]}):"
        elif [ "${mode}" = "fav" ]; then
            show_warning "Favorites only (${#view_items[@]}):"
        fi

        if [ "${#view_items[@]}" -eq 0 ]; then
            show_info "No items to show. [S] Search or [D] Default"
        else
            display_selectable_items "${current}" "${view_items[@]}" "${fav_file}"
        fi

        if [ "${kind}" = "theme" ]; then
            echo -e "${PADDING}${COLOR[secondary]}[R] Random theme${COLOR[reset]}"
        fi
        echo -e "${PADDING}${COLOR[muted]}[T] Toggle favorite (asks number)  [Q] Back/Clear filter${COLOR[reset]}"

        get_input "Select option:" choice

        if ! handle_pagination "${#view_items[@]}"; then
            continue
        fi

        case "${choice}" in
            [Ss])
                get_input "Search text:" query
                if [ -z "${query}" ]; then
                    view_items=("${all_items[@]}"); mode="all"
                else
                    mapfile -t view_items < <(filter_items_search "${query}" "${all_items[@]}")
                    mode="search"; CURRENT_PAGE=0
                fi
                continue
                ;;
            [Ff])
                mapfile -t view_items < <(filter_items_favorites "${fav_file}" "${all_items[@]}")
                mode="fav"; CURRENT_PAGE=0
                continue
                ;;
            [Qq])
                if [ "${mode}" != "all" ]; then
                    view_items=("${all_items[@]}"); mode="all"; CURRENT_PAGE=0; continue
                fi
                return 1
                ;;
            [Tt])
                get_input "Favorite number:" favnum
                if [[ "${favnum}" =~ ^0*[0-9]+$ ]]; then
                    local fidx=$((10#${favnum} - 1))
                    if [ "${fidx}" -ge 0 ] && [ "${fidx}" -lt "${#view_items[@]}" ]; then
                        toggle_favorite "${fav_file}" "$(basename "${view_items[${fidx}]%.*}")"
                    else
                        show_error "Invalid number"
                    fi
                else
                    show_error "Invalid number"
                fi
                get_enter "Press Enter to continue..."
                continue
                ;;
            [Dd])
                if [ "${kind}" = "theme" ]; then
                    rm -f "${COLORS_PROPERTIES}"
                    echo "default" > "${CURRENT_THEME_FILE}"
                    show_success "Theme reset to default"
                else
                    rm -f "${TERMUX_DIR}/font.ttf"
                    echo "default" > "${CURRENT_FONT_FILE}"
                    show_success "Font reset to default"
                fi
                reload_if_available
                return 0
                ;;
            [Rr])
                if [ "${kind}" = "theme" ] && [ "${#all_items[@]}" -gt 0 ]; then
                    local rfile="${all_items[$((RANDOM % ${#all_items[@]}))]}"
                    apply_theme_file "${rfile}"
                    echo "Random theme: $(basename "${rfile}")"
                    preview_theme "${rfile}"
                    reload_if_available
                    show_success "Color theme updated"
                    return 0
                fi
                show_error "Invalid option"
                return 2
                ;;
            *)
                if [[ ${choice} =~ ^0*[0-9]+$ ]]; then
                    local idx=$((10#${choice} - 1))
                    if [ "${idx}" -ge "${#view_items[@]}" ] || [ "${idx}" -lt 0 ]; then
                        show_error "Invalid selection"
                        get_enter "Press Enter to continue..."
                        continue
                    fi
                    local picked="${view_items[${idx}]}"
                    if [ "${kind}" = "theme" ]; then
                        preview_theme "${picked}"
                        get_input "Apply $(basename "${picked}")? [y/N]:" yn
                        if [[ "${yn}" =~ ^[Yy]$ ]]; then
                            apply_theme_file "${picked}"
                            reload_if_available
                            show_success "Color theme updated"
                            return 0
                        fi
                        continue
                    else
                        apply_font_file "${picked}"
                        reload_if_available
                        show_success "Font updated"
                        return 0
                    fi
                else
                    show_error "Invalid option"
                    get_enter "Press Enter to continue..."
                    continue
                fi
                ;;
        esac
    done
}

change_font() {
    local installed_fonts=()
    mapfile -t installed_fonts < <(list_dir_files "${FONTS_DIR}" "*.ttf")
    if [ "${#installed_fonts[@]}" -eq 0 ]; then
        show_error "No fonts found in ${FONTS_DIR}"
        return
    fi
    pick_item_loop font "Font Configuration" "${FAV_FONTS_FILE}" "${installed_fonts[@]}" || true
}

change_colors() {
    local schemes=()
    mapfile -t schemes < <(list_dir_files "${COLORS_DIR}" "*.properties")
    if [ "${#schemes[@]}" -eq 0 ]; then
        show_error "No themes found in ${COLORS_DIR}"
        return
    fi
    pick_item_loop theme "Color Theme Configuration" "${FAV_THEMES_FILE}" "${schemes[@]}" || true
}

change_cursor() {
    clear
    make_banner "Cursor Style Configuration"

    local current_style
    current_style=$(get_property "terminal-cursor-style")
    [ -z "${current_style}" ] && current_style="block"
    local current_blink
    current_blink=$(get_property "terminal-cursor-blink-rate")
    [ -z "${current_blink}" ] && current_blink="0"

    local count=0
    for i in "Block|block" "Underline|underline" "Bar|bar"; do
        IFS="|" read -r name style <<< "${i}"
        echo -en "${PADDING}${COLOR[text]}$((++count)). ${name}"
        [[ "${style}" == "${current_style}" ]] && echo -en " ${COLOR[success]}← USED"
        echo -e "${COLOR[reset]}"
    done

    echo -en "${PADDING}${COLOR[text]}4. Configure Blinking"
    [[ ${current_blink} != "0" ]] && echo -en " ${COLOR[success]}← ENABLED (${current_blink}ms)"
    echo -e "${COLOR[reset]}"

    get_input "Select cursor style [1-4]:" choice

    case ${choice} in
        [1-3])
            local styles=(block underline bar)
            update_property "${TERMUX_PROPERTIES}" "terminal-cursor-style" "${styles[$((choice-1))]}"
            ;;
        4)
            get_input "Enable blinking? [y/N]:" yn
            if [[ ${yn} =~ ^[Yy] ]]; then
                get_input "Enter blink rate (100-2000 ms):" rate
                if [[ ${rate} =~ ^[0-9]+$ ]] && [ "${rate}" -ge 100 ] && [ "${rate}" -le 2000 ]; then
                    update_property "${TERMUX_PROPERTIES}" "terminal-cursor-blink-rate" "${rate}"
                else
                    show_error "Invalid rate (must be 100-2000)"
                    return
                fi
            else
                update_property "${TERMUX_PROPERTIES}" "terminal-cursor-blink-rate" "0"
            fi
            ;;
        *)
            show_error "Invalid option"
            return
            ;;
    esac

    reload_if_available
    show_success "Cursor settings updated"
}

manage_aliases() {
    clear
    RC_FILE=$(get_shell_rc)

    if [ -z "${RC_FILE}" ]; then
        show_error "Unsupported shell! Only bash and zsh are supported."
        return
    fi

    touch "${RC_FILE}" 2>/dev/null

    make_banner "Alias Management"
    show_info "1. Add/Update alias"
    show_info "2. List existing aliases"
    show_info "3. Remove alias"
    get_input "Select option [1-3]:" choice

    case ${choice} in
        1)
            get_input "Enter alias name:" alias_name
            get_input "Enter command:" alias_command
            if [[ ! "${alias_name}" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]]; then
                show_error "Invalid alias name"
                return
            fi
            sed -i "/^alias ${alias_name}=/d" "${RC_FILE}"
            printf 'alias %s=%s\n' "${alias_name}" "'${alias_command}'" >> "${RC_FILE}"
            show_success "Alias applied!"
            ;;
        2)
            make_banner "Existing aliases"
            grep "^alias" "${RC_FILE}" 2>/dev/null || show_info "No aliases found"
            ;;
        3)
            get_input "Enter alias name to remove:" alias_name
            if grep -q "^alias ${alias_name}=" "${RC_FILE}"; then
                sed -i "/^alias ${alias_name}=/d" "${RC_FILE}"
                show_success "Alias removed!"
            else
                show_warning "Alias not found"
            fi
            ;;
        *)
            show_error "Invalid option"
            ;;
    esac
}

configure_motd() {
    clear
    make_banner "MOTD Configuration"

    local status="default"
    [ ! -f "${MOTD_FILE}" ] && status="disabled"
    [ -f "${MOTD_FILE}.bak" ] && status="custom"

    for opt in "1. Disable MOTD|disabled" "2. Enable default MOTD|default" "3. Set custom MOTD|custom"; do
        IFS="|" read -r text mode <<< "${opt}"
        echo -en "${PADDING}${COLOR[text]}${text}"
        [[ "${mode}" == "${status}" ]] && echo -en " ${COLOR[success]}← USED"
        echo -e "${COLOR[reset]}"
    done

    get_input "Select option [1-3]:" choice

    case ${choice} in
        1)
            if [ -f "${MOTD_FILE}" ]; then mv "${MOTD_FILE}" "${MOTD_FILE}.bak" && show_success "MOTD disabled"; else show_warning "MOTD already disabled"; fi
            ;;
        2)
            if [ -f "${MOTD_FILE}.bak" ]; then mv "${MOTD_FILE}.bak" "${MOTD_FILE}" && show_success "Default MOTD restored"; else show_error "Default MOTD backup not found"; fi
            ;;
        3)
            if [ -f "${MOTD_FILE}" ] && [ ! -f "${MOTD_FILE}.bak" ]; then cp "${MOTD_FILE}" "${MOTD_FILE}.bak"; fi
            show_info "Enter your custom MOTD (Ctrl+D when done):"
            cat > "${MOTD_FILE}"
            show_success "Custom MOTD set"
            ;;
        *)  show_error "Invalid option"
            ;;
    esac
}

change_default_directory() {
    clear
    make_banner "Default Directory Configuration"

    local current_dir
    current_dir=$(get_property "default-working-directory")
    [ -z "${current_dir}" ] && current_dir="${HOME}"

    show_info "Current default directory: ${COLOR[highlight]}${current_dir}${COLOR[reset]}"
    show_info "1. Set custom directory"
    show_info "2. Reset to home directory"

    get_input "Select option [1-2]:" choice

    if [[ ${choice} == "1" ]]; then
        get_input "Enter new default directory path:" new_dir
        if [[ -d "${new_dir}" ]]; then
            update_property "${TERMUX_PROPERTIES}" "default-working-directory" "${new_dir}"
            show_success "Default directory updated to: ${new_dir}"
        else
            show_error "Directory does not exist!"
            return
        fi
    elif [[ ${choice} == "2" ]]; then
        sed -i '/^default-working-directory=/d' "${TERMUX_PROPERTIES}" 2>/dev/null || true
        show_success "Reset to home directory"
    else
        show_error "Invalid option"
        return
    fi
}

configure_fullscreen() {
    clear
    make_banner "Fullscreen Configuration"

    local current_fullscreen
    current_fullscreen=$(get_property "fullscreen"); [ -z "${current_fullscreen}" ] && current_fullscreen="false"
    local current_workaround
    current_workaround=$(get_property "use-fullscreen-workaround"); [ -z "${current_workaround}" ] && current_workaround="false"

    show_info "Current settings:"
    echo -e "${PADDING}${COLOR[text]}Fullscreen: ${COLOR[highlight]}${current_fullscreen}${COLOR[reset]}"
    echo -e "${PADDING}${COLOR[text]}Workaround: ${COLOR[highlight]}${current_workaround}${COLOR[reset]}"
    echo
    show_info "1. Toggle fullscreen"
    show_info "2. Toggle fullscreen workaround"
    show_info "3. Reset to default"

    get_input "Select option [1-3]:" choice

    case ${choice} in
        1)
            local new_value; [ "${current_fullscreen}" = "true" ] && new_value="false" || new_value="true"
            update_property "${TERMUX_PROPERTIES}" "fullscreen" "${new_value}"
            show_success "Fullscreen set to: ${new_value}"
            ;;
        2)
            local new_value; [ "${current_workaround}" = "true" ] && new_value="false" || new_value="true"
            update_property "${TERMUX_PROPERTIES}" "use-fullscreen-workaround" "${new_value}"
            show_success "Fullscreen workaround set to: ${new_value}"
            ;;
        3)
            sed -i '/^fullscreen=/d' "${TERMUX_PROPERTIES}" 2>/dev/null || true
            sed -i '/^use-fullscreen-workaround=/d' "${TERMUX_PROPERTIES}" 2>/dev/null || true
            show_success "Reset to default settings"
            ;;
        *)
            show_error "Invalid option"
            return
            ;;
    esac
}

toggle_bool_property() {
    local key="$1"
    local label="$2"
    local cur
    cur=$(get_property "${key}"); [ -z "${cur}" ] && cur="false"
    local new_value; [ "${cur}" = "true" ] && new_value="false" || new_value="true"
    update_property "${TERMUX_PROPERTIES}" "${key}" "${new_value}"
    show_success "${label} set to: ${new_value}"
}

set_enum_property() {
    local key="$1"
    local label="$2"
    shift 2
    local -a options=("$@")
    local cur
    cur=$(get_property "${key}")
    echo -e "${PADDING}${COLOR[text]}Current ${label}: ${COLOR[highlight]}${cur:-<default>}${COLOR[reset]}"
    local i=1
    for opt in "${options[@]}"; do
        echo -en "${PADDING}${COLOR[text]}${i}. ${opt}"
        [ "${opt}" = "${cur}" ] && echo -en " ${COLOR[success]}← USED"
        echo -e "${COLOR[reset]}"
        i=$((i+1))
    done
    echo -e "${PADDING}${COLOR[text]}${i}. Reset (remove line)${COLOR[reset]}"
    get_input "Select option:" choice
    if [[ "${choice}" =~ ^[0-9]+$ ]]; then
        local idx=$((choice - 1))
        if [ "${idx}" -ge 0 ] && [ "${idx}" -lt "${#options[@]}" ]; then
            update_property "${TERMUX_PROPERTIES}" "${key}" "${options[${idx}]}"
            show_success "${label} set to: ${options[${idx}]}"
        elif [ "${idx}" -eq "${#options[@]}" ]; then
            sed -i "/^${key}=/d" "${TERMUX_PROPERTIES}" 2>/dev/null || true
            show_success "${label} reset to default"
        else
            show_error "Invalid option"
        fi
    else
        show_error "Invalid option"
    fi
}

set_int_property() {
    local key="$1"
    local label="$2"
    local min="$3"
    local max="$4"
    local cur
    cur=$(get_property "${key}")
    echo -e "${PADDING}${COLOR[text]}Current ${label}: ${COLOR[highlight]}${cur:-<default>}${COLOR[reset]}"
    get_input "New value (${min}-${max}, empty to reset):" val
    if [ -z "${val}" ]; then
        sed -i "/^${key}=/d" "${TERMUX_PROPERTIES}" 2>/dev/null || true
        show_success "${label} reset to default"
        return
    fi
    # allow floats for toolbar height
    if [[ "${val}" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        local intpart="${val%%.*}"
        if [ "${intpart}" -ge "${min}" ] 2>/dev/null; then
            update_property "${TERMUX_PROPERTIES}" "${key}" "${val}"
            show_success "${label} set to: ${val}"
        else
            show_error "Out of range (${min}-${max})"
        fi
    else
        show_error "Invalid value"
    fi
}

configure_behavior() {
    clear
    make_banner "Terminal Behavior"

    local bell back vol night keysstyle
    bell=$(get_property "bell-character"); [ -z "${bell}" ] && bell="vibrate"
    back=$(get_property "back-key"); [ -z "${back}" ] && back="back"
    vol=$(get_property "volume-keys"); [ -z "${vol}" ] && vol="virtual"
    night=$(get_property "night-mode"); [ -z "${night}" ] && night="system"
    keysstyle=$(get_property "extra-keys-style"); [ -z "${keysstyle}" ] && keysstyle="default"

    show_info "Bell character: ${COLOR[highlight]}${bell}${COLOR[reset]}"
    show_info "Back key: ${COLOR[highlight]}${back}${COLOR[reset]}"
    show_info "Volume keys: ${COLOR[highlight]}${vol}${COLOR[reset]}"
    show_info "Night mode: ${COLOR[highlight]}${night}${COLOR[reset]}"
    show_info "Extra keys style: ${COLOR[highlight]}${keysstyle}${COLOR[reset]}"
    echo
    show_info " 1. Bell character (vibrate/beep/ignore)"
    show_info " 2. Back key (back/escape)"
    show_info " 3. Volume keys (virtual/volume)"
    show_info " 4. Night mode (system/true/false)"
    show_info " 5. Extra keys style"
    show_info " 6. Extra keys preset"
    show_info " 7. Horizontal margin (0-100 dp, default 3)"
    show_info " 8. Vertical margin (0-100 dp, default 0)"
    show_info " 9. Scrollback rows (100-50000, default 2000)"
    show_info "10. Toolbar height (0.4-3.0, default 1)"
    show_info "11. Hide soft keyboard on startup (toggle)"
    show_info "12. Tap opens URL (toggle)"
    show_info "13. Force black UI / night toggle (toggle use-black-ui legacy)"
    get_input "Select option [1-13]:" choice

    case ${choice} in
        1) set_enum_property bell-character "Bell character" vibrate beep ignore ;;
        2) set_enum_property back-key "Back key" back escape ;;
        3) set_enum_property volume-keys "Volume keys" virtual volume ;;
        4) set_enum_property night-mode "Night mode" system true false ;;
        5) set_enum_property extra-keys-style "Extra keys style" default arrows-only arrows-all all none ;;
        6) apply_extra_keys_preset ;;
        7) set_int_property terminal-margin-horizontal "Horizontal margin" 0 100 ;;
        8) set_int_property terminal-margin-vertical "Vertical margin" 0 100 ;;
        9) set_int_property terminal-transcript-rows "Scrollback rows" 100 50000 ;;
        10) set_int_property terminal-toolbar-height "Toolbar height" 0 3 ;;
        11) toggle_bool_property hide-soft-keyboard-on-startup "Hide soft keyboard on startup" ;;
        12) toggle_bool_property terminal-onclick-url-open "Tap opens URL" ;;
        13) toggle_bool_property use-black-ui "Use black UI (legacy)" ;;
        *) show_error "Invalid option"; return ;;
    esac
    reload_if_available
}

apply_extra_keys_preset() {
    show_info "Extra keys presets:"
    show_info "1. Default (ESC TAB CTRL ALT arrows)"
    show_info "2. Two rows (navigation + paging)"
    show_info "3. Vim/editor friendly"
    show_info "4. Minimal (single row)"
    show_info "5. Custom (enter your one-line value)"
    show_info "6. Remove extra-keys (app default)"
    get_input "Select preset [1-6]:" preset

    case ${preset} in
        1)
            update_property "${TERMUX_PROPERTIES}" "extra-keys" "[[ESC,TAB,CTRL,ALT,{key: '-', popup: '|'},DOWN,UP]]"
            show_success "Extra keys preset applied"
            ;;
        2)
            update_property "${TERMUX_PROPERTIES}" "extra-keys" "[['ESC','/','-','HOME','UP','END','PGUP'],['TAB','CTRL','ALT','LEFT','DOWN','RIGHT','PGDN']]"
            show_success "Extra keys preset applied"
            ;;
        3)
            update_property "${TERMUX_PROPERTIES}" "extra-keys" "[[ESC,TAB,CTRL,ALT,LEFT,RIGHT,UP,DOWN]]"
            show_success "Extra keys preset applied"
            ;;
        4)
            update_property "${TERMUX_PROPERTIES}" "extra-keys" "[[ESC,CTRL,ALT,TAB]]"
            show_success "Extra keys preset applied"
            ;;
        5)
            get_input "extra-keys value (one line):" custom
            if [ -n "${custom}" ]; then
                update_property "${TERMUX_PROPERTIES}" "extra-keys" "${custom}"
                show_success "Custom extra keys applied"
            else
                show_warning "Empty value, nothing changed"
            fi
            ;;
        6)
            sed -i '/^extra-keys=/d' "${TERMUX_PROPERTIES}" 2>/dev/null || true
            show_success "Extra keys reset to app default"
            ;;
        *)
            show_error "Invalid option"
            ;;
    esac
}

make_backup() {
    mkdir -p "${BACKUP_DIR}"
    local stamp
    stamp=$(date +%Y%m%d-%H%M%S)
    local dest="${BACKUP_DIR}/${stamp}"
    mkdir -p "${dest}"
    local count=0
    for f in "${TERMUX_PROPERTIES}" "${COLORS_PROPERTIES}" "${TERMUX_DIR}/font.ttf"; do
        if [ -f "${f}" ]; then cp "${f}" "${dest}/"; count=$((count+1)); fi
    done
    for meta in "${CURRENT_THEME_FILE}" "${CURRENT_FONT_FILE}"; do
        if [ -f "${meta}" ]; then cp "${meta}" "${dest}/"; count=$((count+1)); fi
    done
    if [ "${count}" -gt 0 ]; then
        show_success "Backup created: ${dest}"
    else
        show_warning "Nothing to backup yet"
    fi
}

restore_backup_interactive() {
    clear
    make_banner "Restore Backup"
    mkdir -p "${BACKUP_DIR}"
    local backups=()
    local d
    shopt -s nullglob
    for d in "${BACKUP_DIR}"/*; do [ -d "${d}" ] && backups+=("${d}"); done
    shopt -u nullglob
    if [ "${#backups[@]}" -eq 0 ]; then
        show_warning "No backups found. Create one from Backup Manager first."
        return
    fi
    local i=1
    for b in "${backups[@]}"; do
        echo -e "${PADDING}${COLOR[text]}${i}. $(basename "${b}")${COLOR[reset]}"
        i=$((i+1))
    done
    get_input "Select backup number:" choice
    if [[ "${choice}" =~ ^[0-9]+$ ]]; then
        local idx=$((choice - 1))
        if [ "${idx}" -ge 0 ] && [ "${idx}" -lt "${#backups[@]}" ]; then
            local src="${backups[${idx}]}"
            [ -f "${src}/termux.properties" ] && cp "${src}/termux.properties" "${TERMUX_PROPERTIES}"
            [ -f "${src}/colors.properties" ] && cp "${src}/colors.properties" "${COLORS_PROPERTIES}"
            [ -f "${src}/font.ttf" ] && cp "${src}/font.ttf" "${TERMUX_DIR}/font.ttf"
            [ -f "${src}/.current_theme" ] && cp "${src}/.current_theme" "${CURRENT_THEME_FILE}"
            [ -f "${src}/.current_font" ] && cp "${src}/.current_font" "${CURRENT_FONT_FILE}"
            reload_if_available
            show_success "Restored backup: $(basename "${src}")"
        else
            show_error "Invalid selection"
        fi
    else
        show_error "Invalid option"
    fi
}

backup_manager() {
    clear
    make_banner "Backup Manager"
    show_info "1. Create backup now"
    show_info "2. Restore from backup"
    show_info "3. List backups"
    get_input "Select option [1-3]:" choice
    case ${choice} in
        1) make_backup ;;
        2) restore_backup_interactive ;;
        3)
            if [ -d "${BACKUP_DIR}" ]; then ls -1 "${BACKUP_DIR}" 2>/dev/null || show_info "No backups"; else show_info "No backups"; fi
            ;;
        *) show_error "Invalid option" ;;
    esac
}

install_custom_theme() {
    clear
    make_banner "Install Custom Theme"
    show_info "Paste a local path or an https URL (.properties)."
    show_info "Leave empty to cancel. File is validated before use."
    get_input "Path or URL:" src
    [ -z "${src}" ] && return
    local tmpfile=""
    if [[ "${src}" =~ ^https?:// ]]; then
        tmpfile=$(mktemp "${TMPDIR:-${PREFIX}/tmp}/termuxify-theme.XXXXXX")
        if ! curl -sfL -o "${tmpfile}" "${src}"; then
            show_error "Download failed"
            rm -f "${tmpfile}"
            return
        fi
    elif [ -f "${src}" ]; then
        tmpfile="${src}"
    else
        show_error "File not found: ${src}"
        return
    fi
    if ! validate_theme_file "${tmpfile}"; then
        show_error "Not a valid Termux theme (needs background/foreground/cursor/color0-color15 hex)"
        [ "${tmpfile}" != "${src}" ] && rm -f "${tmpfile}"
        return
    fi
    local base
    base=$(basename "${src}")
    base="${base%%\?*}"
    [[ "${base}" == *.properties ]] || base="${base}.properties"
    local dest="${COLORS_DIR}/${base}"
    if [ -e "${dest}" ]; then
        get_input "Overwrite ${base}? [y/N]:" yn
        [[ "${yn}" =~ ^[Yy]$ ]] || { [ "${tmpfile}" != "${src}" ] && rm -f "${tmpfile}"; show_warning "Cancelled"; return; }
    fi
    if [ "${dest}" -ef "${tmpfile}" ] 2>/dev/null; then
        show_warning "That file is already installed"
        return
    fi
    cp "${tmpfile}" "${dest}"
    [ "${tmpfile}" != "${src}" ] && rm -f "${tmpfile}"
    apply_theme_file "${dest}"
    reload_if_available
    show_success "Custom theme installed and applied: ${base}"
}

install_custom_font() {
    clear
    make_banner "Install Custom Font"
    show_info "Paste a local path or an https URL (.ttf)."
    show_info "Leave empty to cancel. File is validated (size + signature)."
    get_input "Path or URL:" src
    [ -z "${src}" ] && return
    local tmpfile=""
    if [[ "${src}" =~ ^https?:// ]]; then
        tmpfile=$(mktemp "${TMPDIR:-${PREFIX}/tmp}/termuxify-font.XXXXXX")
        if ! curl -sfL -o "${tmpfile}" "${src}"; then
            show_error "Download failed"
            rm -f "${tmpfile}"
            return
        fi
    elif [ -f "${src}" ]; then
        tmpfile="${src}"
    else
        show_error "File not found: ${src}"
        return
    fi
    if ! validate_font_file "${tmpfile}"; then
        show_error "Not a valid TTF font file"
        [ "${tmpfile}" != "${src}" ] && rm -f "${tmpfile}"
        return
    fi
    local base
    base=$(basename "${src}")
    base="${base%%\?*}"
    [[ "${base}" == *.ttf ]] || base="${base}.ttf"
    local dest="${FONTS_DIR}/${base}"
    if [ -e "${dest}" ]; then
        get_input "Overwrite ${base}? [y/N]:" yn
        [[ "${yn}" =~ ^[Yy]$ ]] || { [ "${tmpfile}" != "${src}" ] && rm -f "${tmpfile}"; show_warning "Cancelled"; return; }
    fi
    if [ "${dest}" -ef "${tmpfile}" ] 2>/dev/null; then
        show_warning "That file is already installed"
        return
    fi
    cp "${tmpfile}" "${dest}"
    [ "${tmpfile}" != "${src}" ] && rm -f "${tmpfile}"
    apply_font_file "${dest}"
    reload_if_available
    show_success "Custom font installed and applied: ${base}"
}

show_about() {
    clear
    make_banner "About TermuXify"

    echo -e "${PADDING}${COLOR[text]}Version: ${COLOR[highlight]}${VERSION}${COLOR[reset]}"
    echo -e "${PADDING}${COLOR[text]}Author:  ${COLOR[highlight]}${AUTHOR}${COLOR[reset]}"
    echo -e "${PADDING}${COLOR[text]}GitHub:  ${COLOR[highlight]}${GITHUB}${COLOR[reset]}"
    echo
    show_info "Terminal customization tool for Termux"
    show_info "Themes: ${COLOR_DIR_COUNT:-}  Fonts: ${FONT_DIR_COUNT:-}"
}

print_help() {
    cat <<EOF
TermuXify v${VERSION} - Terminal customization tool for Termux

Usage:
  termuxify                 Interactive menu
  termuxify --list-themes   List themes (numbered)
  termuxify --list-fonts    List fonts (numbered)
  termuxify --theme <name>  Apply theme by name (or path/URL)
  termuxify --font <name>   Apply font by name (or path/URL)
  termuxify --random-theme  Apply a random theme
  termuxify --random        Alias for --random-theme
  termuxify --current       Show current theme and font
  termuxify --backup        Create a backup now
  termuxify --restore <dir> Restore backup from ~/.termux/backups/<dir>
  termuxify --reset         Reset theme+font to default
  termuxify --doctor        Check paths, counts and validity
  termuxify --search <text> Search themes and fonts
  termuxify --help          This help

Names match case-insensitively; partial matches work.
Examples:
  termuxify --theme dracula
  termuxify --theme "https://example.com/my-theme.properties"
  termuxify --font "JetBrains Mono"
  termuxify --search catppuccin
EOF
}

doctor() {
    echo "TermuXify doctor"
    echo "  VERSION: ${VERSION}"
    echo "  SCRIPT_DIR: ${SCRIPT_DIR}"
    echo "  PREFIX: ${PREFIX:-<unset>}"
    echo "  COLORS_DIR: ${COLORS_DIR} (exists: $([ -d "${COLORS_DIR}" ] && echo yes || echo NO))"
    echo "  FONTS_DIR: ${FONTS_DIR} (exists: $([ -d "${FONTS_DIR}" ] && echo yes || echo NO))"
    local themes fonts
    themes=$(list_dir_files "${COLORS_DIR}" "*.properties" | grep -c . || true)
    fonts=$(list_dir_files "${FONTS_DIR}" "*.ttf" | grep -c . || true)
    echo "  themes: ${themes}"
    echo "  fonts: ${fonts}"
    echo "  termux-reload-settings: $(command -v termux-reload-settings >/dev/null 2>&1 && echo found || echo 'not found')"
    echo "  curl: $(command -v curl >/dev/null 2>&1 && echo found || echo 'not found')"
    echo "  current theme: $(get_current_theme)"
    echo "  current font: $(get_current_font)"
    local bad=0 total=0 f
    while IFS= read -r f; do
        [ -n "${f}" ] || continue
        total=$((total+1))
        validate_theme_file "${f}" || { bad=$((bad+1)); echo "  INVALID theme: ${f}"; }
    done < <(list_dir_files "${COLORS_DIR}" "*.properties")
    echo "  invalid themes: ${bad}/${total}"
}

cli_list() {
    local kind="$1"
    local files=()
    if [ "${kind}" = "theme" ]; then
        mapfile -t files < <(list_dir_files "${COLORS_DIR}" "*.properties")
    else
        mapfile -t files < <(list_dir_files "${FONTS_DIR}" "*.ttf")
    fi
    local i=1
    local current=""
    if [ "${kind}" = "theme" ]; then current=$(get_current_theme); else current=$(get_current_font); fi
    for f in "${files[@]}"; do
        printf '%3d  %s\n' "${i}" "$(basename "${f%.*}")"
        i=$((i+1))
    done
    echo "Current: ${current%.*}"
}

cli_current() {
    echo "Theme: $(get_current_theme)"
    echo "Font:  $(get_current_font)"
}

cli_search() {
    local q="$1"
    local files=()
    mapfile -t files < <(list_dir_files "${COLORS_DIR}" "*.properties")
    echo "Themes matching '${q}':"
    local found=0
    for f in "${files[@]}"; do
        case "$(basename "${f%.*}" | tr '[:upper:]' '[:lower:]')" in
            *"$(printf '%s' "${q}" | tr '[:upper:]' '[:lower:]')"*) echo "  $(basename "${f%.*}")"; found=1 ;;
        esac
    done
    [ "${found}" -eq 0 ] && echo "  (none)"
    mapfile -t files < <(list_dir_files "${FONTS_DIR}" "*.ttf")
    echo "Fonts matching '${q}':"
    found=0
    for f in "${files[@]}"; do
        case "$(basename "${f%.*}" | tr '[:upper:]' '[:lower:]')" in
            *"$(printf '%s' "${q}" | tr '[:upper:]' '[:lower:]')"*) echo "  $(basename "${f%.*}")"; found=1 ;;
        esac
    done
    [ "${found}" -eq 0 ] && echo "  (none)"
}

cli_apply_theme() {
    local target="$1"
    backup_properties
    if [[ "${target}" =~ ^https?:// ]] || [ -f "${target}" ]; then
        local tmpfile=""
        if [[ "${target}" =~ ^https?:// ]]; then
            tmpfile=$(mktemp "${TMPDIR:-${PREFIX}/tmp}/termuxify-theme.XXXXXX")
            curl -sfL -o "${tmpfile}" "${target}" || { echo "Download failed" >&2; rm -f "${tmpfile}"; return 1; }
        else
            tmpfile="${target}"
        fi
        if ! validate_theme_file "${tmpfile}"; then
            echo "Invalid theme file" >&2
            [ "${tmpfile}" != "${target}" ] && rm -f "${tmpfile}"
            return 1
        fi
        local base
        base=$(basename "${target}")
        base="${base%%\?*}"
        [[ "${base}" == *.properties ]] || base="${base}.properties"
        local dest="${COLORS_DIR}/${base}"
        if [ "${dest}" -ef "${tmpfile}" ] 2>/dev/null; then
            apply_theme_file "${dest}"
        else
            cp "${tmpfile}" "${dest}"
            apply_theme_file "${dest}"
        fi
        [ "${tmpfile}" != "${target}" ] && rm -f "${tmpfile}"
        reload_if_available
        echo "Theme applied: ${base}"
        return 0
    fi
    local files=()
    mapfile -t files < <(list_dir_files "${COLORS_DIR}" "*.properties")
    local found
    found=$(find_item_by_name "${target}" "${files[@]}") || { echo "Theme not found: ${target}" >&2; return 1; }
    apply_theme_file "${found}"
    reload_if_available
    echo "Theme applied: $(basename "${found}")"
}

cli_apply_font() {
    local target="$1"
    backup_properties
    if [[ "${target}" =~ ^https?:// ]] || [ -f "${target}" ]; then
        local tmpfile=""
        if [[ "${target}" =~ ^https?:// ]]; then
            tmpfile=$(mktemp "${TMPDIR:-${PREFIX}/tmp}/termuxify-font.XXXXXX")
            curl -sfL -o "${tmpfile}" "${target}" || { echo "Download failed" >&2; rm -f "${tmpfile}"; return 1; }
        else
            tmpfile="${target}"
        fi
        if ! validate_font_file "${tmpfile}"; then
            echo "Invalid font file" >&2
            [ "${tmpfile}" != "${target}" ] && rm -f "${tmpfile}"
            return 1
        fi
        local base
        base=$(basename "${target}")
        base="${base%%\?*}"
        [[ "${base}" == *.ttf ]] || base="${base}.ttf"
        local dest="${FONTS_DIR}/${base}"
        if [ "${dest}" -ef "${tmpfile}" ] 2>/dev/null; then
            apply_font_file "${dest}"
        else
            cp "${tmpfile}" "${dest}"
            apply_font_file "${dest}"
        fi
        [ "${tmpfile}" != "${target}" ] && rm -f "${tmpfile}"
        reload_if_available
        echo "Font applied: ${base}"
        return 0
    fi
    local files=()
    mapfile -t files < <(list_dir_files "${FONTS_DIR}" "*.ttf")
    local found
    found=$(find_item_by_name "${target}" "${files[@]}") || { echo "Font not found: ${target}" >&2; return 1; }
    apply_font_file "${found}"
    reload_if_available
    echo "Font applied: $(basename "${found}")"
}

cli_random_theme() {
    backup_properties
    local files=()
    mapfile -t files < <(list_dir_files "${COLORS_DIR}" "*.properties")
    [ "${#files[@]}" -gt 0 ] || { echo "No themes found" >&2; return 1; }
    local rfile="${files[$((RANDOM % ${#files[@]}))]}"
    apply_theme_file "${rfile}"
    reload_if_available
    echo "Random theme applied: $(basename "${rfile}")"
}

cli_restore() {
    local name="$1"
    local src="${BACKUP_DIR}/${name}"
    [ -d "${src}" ] || { echo "Backup not found: ${src}" >&2; return 1; }
    mkdir -p "${TERMUX_DIR}"
    [ -f "${src}/termux.properties" ] && cp "${src}/termux.properties" "${TERMUX_PROPERTIES}"
    [ -f "${src}/colors.properties" ] && cp "${src}/colors.properties" "${COLORS_PROPERTIES}"
    [ -f "${src}/font.ttf" ] && cp "${src}/font.ttf" "${TERMUX_DIR}/font.ttf"
    [ -f "${src}/.current_theme" ] && cp "${src}/.current_theme" "${CURRENT_THEME_FILE}"
    [ -f "${src}/.current_font" ] && cp "${src}/.current_font" "${CURRENT_FONT_FILE}"
    reload_if_available
    echo "Restored backup: ${name}"
}

cli_reset() {
    backup_properties
    rm -f "${COLORS_PROPERTIES}" "${TERMUX_DIR}/font.ttf"
    echo "default" > "${CURRENT_THEME_FILE}"
    echo "default" > "${CURRENT_FONT_FILE}"
    reload_if_available
    echo "Reset to default theme and font"
}

main() {
    if [ "$#" -gt 0 ]; then
        case "$1" in
            --help|-h|help)
                print_help
                return 0
                ;;
            --list-themes)
                cli_list theme
                return 0
                ;;
            --list-fonts)
                cli_list font
                return 0
                ;;
            --theme)
                [ "$#" -ge 2 ] || { echo "--theme needs a name" >&2; return 1; }
                cli_apply_theme "$2"
                return $?
                ;;
            --font)
                [ "$#" -ge 2 ] || { echo "--font needs a name" >&2; return 1; }
                cli_apply_font "$2"
                return $?
                ;;
            --random-theme|--random)
                cli_random_theme
                return $?
                ;;
            --current)
                cli_current
                return 0
                ;;
            --backup)
                mkdir -p "${BACKUP_DIR}"
                local stamp; stamp=$(date +%Y%m%d-%H%M%S)
                local dest="${BACKUP_DIR}/${stamp}"
                mkdir -p "${dest}"
                local count=0 f
                for f in "${TERMUX_PROPERTIES}" "${COLORS_PROPERTIES}" "${TERMUX_DIR}/font.ttf" "${CURRENT_THEME_FILE}" "${CURRENT_FONT_FILE}"; do
                    if [ -f "${f}" ]; then cp "${f}" "${dest}/"; count=$((count+1)); fi
                done
                if [ "${count}" -gt 0 ]; then echo "Backup created: ${dest}"; else echo "Nothing to backup yet"; fi
                return 0
                ;;
            --restore)
                [ "$#" -ge 2 ] || { echo "--restore needs a backup name" >&2; return 1; }
                cli_restore "$2"
                return $?
                ;;
            --reset)
                cli_reset
                return $?
                ;;
            --doctor)
                doctor
                return 0
                ;;
            --search)
                [ "$#" -ge 2 ] || { echo "--search needs text" >&2; return 1; }
                cli_search "$2"
                return 0
                ;;
            *)
                echo "Unknown option: $1" >&2
                print_help >&2
                return 1
                ;;
        esac
    fi

    backup_properties
    COLOR_DIR_COUNT=$(list_dir_files "${COLORS_DIR}" "*.properties" | grep -c . || true)
    FONT_DIR_COUNT=$(list_dir_files "${FONTS_DIR}" "*.ttf" | grep -c . || true)
    export COLOR_DIR_COUNT FONT_DIR_COUNT

    while true; do
        banner

        current_theme=$(get_current_theme)
        current_font=$(get_current_font)

        echo -e "${PADDING}${COLOR[primary]}Current Configuration${COLOR[reset]}"
        echo -e "${PADDING}${COLOR[text]}Theme: ${COLOR[highlight]}${current_theme%.*}${COLOR[reset]}"
        echo -e "${PADDING}${COLOR[text]}Font:  ${COLOR[highlight]}${current_font%.*}${COLOR[reset]}\n"

        show_header "APPEARANCE"
        show_info " 1. Font Style"
        show_info " 2. Color Theme"
        show_info " 3. Cursor Style"
        show_info " 4. Install custom theme/font"
        echo
        show_header "CONFIGURATION"
        show_info " 5. MOTD"
        show_info " 6. Default Directory"
        show_info " 7. Fullscreen"
        show_info " 8. Terminal Behavior"
        echo
        show_header "MANAGEMENT"
        show_info " 9. Aliases"
        show_info "10. Backup Manager"
        show_info "11. About"
        show_info "12. Exit"

        echo
        get_input "Your choice [1-12]:" choice

        case ${choice} in
            1) change_font ;;
            2) change_colors ;;
            3) change_cursor ;;
            4)
                clear
                make_banner "Install Custom"
                show_info "1. Install custom theme (path or URL)"
                show_info "2. Install custom font (path or URL)"
                get_input "Select option [1-2]:" sub
                case ${sub} in
                    1) install_custom_theme ;;
                    2) install_custom_font ;;
                    *) show_error "Invalid option" ;;
                esac
                ;;
            5) configure_motd ;;
            6) change_default_directory ;;
            7) configure_fullscreen ;;
            8) configure_behavior ;;
            9) manage_aliases ;;
            10) backup_manager ;;
            11) show_about ;;
            12) show_success "Thanks for using TermuXify!\n" && exit 0 ;;
            *) show_error "Invalid option" ;;
        esac

        echo
        get_enter "Press Enter to continue..."
    done
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
