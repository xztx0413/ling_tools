#!/system/bin/sh
# ===================================================
# L i n g   T o o l s   V1.3test
# 作者：是阿澪呀 (Ling)
# 邮箱：177286017@qq.com
# ===================================================
if [ -t 1 ] && command -v tput >/dev/null 2>&1 && [ "$(tput colors)" -ge 8 ]; then
    BOLD=$(tput bold); RED=$(tput setaf 1); GREEN=$(tput setaf 2); YELLOW=$(tput setaf 3)
    BLUE=$(tput setaf 4); MAGENTA=$(tput setaf 5); CYAN=$(tput setaf 6); WHITE=$(tput setaf 7)
    RESET=$(tput sgr0)
else
    BOLD='\033[1m'; RED='\033[31m'; GREEN='\033[32m'; YELLOW='\033[33m'
    BLUE='\033[34m'; MAGENTA='\033[35m'; CYAN='\033[36m'; WHITE='\033[37m'
    RESET='\033[0m'
fi

active_slot="未知"

start_action() { echo "${YELLOW}${BOLD}✨ $1 ✨${RESET}"; }
action_ok() { echo "${GREEN}${BOLD}🎉 $1 🎉${RESET}"; }
action_fail() { echo "${RED}${BOLD}💔 $1 💔${RESET}"; }
action_info() { echo "${CYAN}${BOLD}🌸 $1 🌸${RESET}"; }

check_root() {
   
    if [ "$(id -u)" != "0" ]; then
        action_fail "这个操作需要 root 权限哟~ 请先切换到 root 用户再试试看喵~"
        return 1
    fi
    return 0
}

find_real_partition_node() {
    local part_name="$1"
    local node=""
    
    for base in /dev/block/by-name /dev/block/bootdevice/by-name /dev/block/platform/*/by-name; do
        if [ -L "$base/$part_name" ]; then
            node="$base/$part_name"
            break
        elif [ -e "$base/$part_name" ]; then
            node="$base/$part_name"
            break
        fi
    done
    
    if [ -n "$node" ] && [ -L "$node" ]; then
        local real_node=$(readlink -f "$node" 2>/dev/null)
        if [ -b "$real_node" ]; then
            echo "$real_node"
            return 0
        fi
    elif [ -n "$node" ] && [ -b "$node" ]; then
        echo "$node"
        return 0
    fi
    
    action_info "在 by-name 中没找到 $part_name，正在 /dev/block 里搜索……"
    local search_paths="/dev/block /dev/block/platform"
    local found=""
    for search in $search_paths; do
        found=$(find "$search" -type b -name "*$part_name*" 2>/dev/null | head -1)
        [ -n "$found" ] && break
    done
    
    if [ -n "$found" ] && [ -b "$found" ]; then
        echo "$found"
        return 0
    fi
    
    return 1
}

get_partition_size_bytes() {
    local node="$1"
    local size=""

    if command -v blockdev >/dev/null 2>&1; then
        size=$(blockdev --getsize64 "$node" 2>/dev/null)
        [ -n "$size" ] && { echo "$size"; return; }
    fi

    local major_minor=$(stat -L -c '%t:%T' "$node" 2>/dev/null)
    if [ -n "$major_minor" ]; then
        local major_hex=${major_minor%:*}
        local minor_hex=${major_minor#*:}
        local major_dec=$((16#$major_hex))
        local minor_dec=$((16#$minor_hex))
        size=$(awk -v maj=$major_dec -v min=$minor_dec '$1==maj && $2==min {print $3}' /proc/partitions)
        if [ -n "$size" ]; then
            echo $((size * 512))
            return
        fi
    fi

    local real_path=$(readlink -f "$node")
    local dev_name=$(basename "$real_path")
    if [ -e "/sys/block/$dev_name/size" ]; then
        local blocks=$(cat "/sys/block/$dev_name/size" 2>/dev/null)
        if [ -n "$blocks" ]; then
            echo $((blocks * 512))
            return
        fi
    fi

    echo ""
}

format_size() {
    local bytes=$1
    if [ -z "$bytes" ] || [ "$bytes" -le 0 ]; then
        echo "??"
        return
    fi
    if command -v numfmt >/dev/null 2>&1; then
        numfmt --to=iec "$bytes" 2>/dev/null || echo "??"
    else
        if [ $bytes -ge 1073741824 ]; then
            echo "$((bytes / 1073741824))G"
        elif [ $bytes -ge 1048576 ]; then
            echo "$((bytes / 1048576))M"
        elif [ $bytes -ge 1024 ]; then
            echo "$((bytes / 1024))K"
        else
            echo "${bytes}B"
        fi
    fi
}

show_disclaimer() {
    clear
    echo "${RED}${BOLD}═════════════════════════════════════════════${RESET}"
    echo "${RED}${BOLD}                 ⚠️ 重要风险提示 ⚠️                 ${RESET}"
    echo "${RED}${BOLD}═════════════════════════════════════════════${RESET}"
    echo ""
    echo "${YELLOW}以下操作有风险，请认真对待哟~${RESET}"
    echo "${YELLOW}  • 设备可能变砖，无法开机${RESET}"
    echo "${YELLOW}  • 全部数据可能丢失${RESET}"
    echo "${YELLOW}  • 部分硬件功能可能失效（如相机、指纹）${RESET}"
    echo "${YELLOW}  • 安全性降低，保修失效${RESET}"
    echo ""
    echo "${WHITE}操作前请务必完成以下准备：${RESET}"
    echo "${WHITE}  1. 备份所有重要数据到电脑或云端${RESET}"
    echo "${WHITE}  2. 确保电量充足（建议大于50%）${RESET}"
    echo "${WHITE}  3. 学会救砖方法（如 fastboot 刷机）${RESET}"
    echo ""
    echo "${CYAN}本工具仅供学习交流，请于24小时内删除。${RESET}"
    echo "${RED}作者不承担任何因使用本工具造成的直接或间接损失，包括但不限于变砖、数据丢失、硬件损坏等。${RESET}"
    echo ""
    echo "${YELLOW}如果无法接受以上风险，请立即停止操作。${RESET}"
    echo ""
    echo -n "${BOLD}是否接受风险并继续？ (y/n) ${RESET}"
}

boot_animation() {
    clear
    echo "${CYAN}${BOLD}═════════════════════════════════════════${RESET}"
    echo "${CYAN}${BOLD}          L i n g   T o o l s  v1.3         ${RESET}"
    echo "${CYAN}${BOLD}        ~ 阿澪的魔法工具箱 ~ 喵~            ${RESET}"
    echo "${CYAN}${BOLD}══════════════════════════════════════════${RESET}"
    echo ""
    local spin='✨🌟⭐💫'
    for i in 1 2 3 4 5 6 7 8 9 10; do
        printf "\r${YELLOW}正在加载魔法… [%-10s] %d%% ${spin:$((i%4)):1}${RESET}" \
               "$(printf '#%.0s' $(seq 1 $i))" $((i*10))
        sleep 0.1
    done
    printf "\n${GREEN}${BOLD}🎉 加载完成！🎉${RESET}\n"
    sleep 0.5
    printf "\n${GREEN}${BOLD}📦 版本: V1.3 📦${RESET}\n"
    sleep 0.5
    printf "\n${GREEN}${BOLD}✅ 校验通过 ✅${RESET}\n"
    sleep 0.5
    clear
}

show_logo() {
    echo "${MAGENTA}${BOLD}"
    echo "  ██╗     ██╗███╗   ██╗ ██████╗ "
    echo "  ██║     ██║████╗  ██║██╔════╝ "
    echo "  ██║     ██║██╔██╗ ██║██║  ███╗"
    echo "  ██║     ██║██║╚██╗██║██║   ██║"
    echo "  ███████╗██║██║ ╚████║╚██████╔╝"
    echo "  ╚══════╝╚═╝╚═╝  ╚═══╝ ╚═════╝ "
    echo "${RESET}"
    echo "${GREEN}${BOLD}作者：是阿澪呀${RESET}    ${YELLOW}${BOLD}当前时间：$(date +"%Y-%m-%d %H:%M:%S")${RESET}"
    echo "────────────────────────────────────────────"
}

get_device_info() {
    start_action "正在读取设备信息..."
    brand=$(getprop ro.product.brand 2>/dev/null || getprop ro.product.manufacturer 2>/dev/null)
    model=$(getprop ro.product.model 2>/dev/null)
    device_model="${brand} ${model}"; [ -z "$brand" ] && device_model="$model"; [ -z "$model" ] && device_model="未知"
    kernel=$(uname -r 2>/dev/null || echo "未知")
    android=$(getprop ro.build.version.release 2>/dev/null || echo "未知")
    if [ -r /proc/meminfo ]; then
        mem_kb=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
        mem_gb=$(awk "BEGIN {printf \"%.1f\", $mem_kb/1024/1024}")
    else
        mem_gb="未知"
    fi
    if df -k /data >/dev/null 2>&1; then
        set -- $(df -k /data | tail -1 | awk '{print $2,$3,$4}')
        total_kb=$1; used_kb=$2; avail_kb=$3
        total_gb=$(( (total_kb + 512*1024) / 1024 / 1024 ))
        used_gb=$(( (used_kb + 512*1024) / 1024 / 1024 ))
        avail_gb=$(( (avail_kb + 512*1024) / 1024 / 1024 ))
        storage="${total_gb}G（已用 ${used_gb}G，可用 ${avail_gb}G）"
    else
        storage="未知"
    fi
    if command -v bootctl >/dev/null 2>&1; then
        slot_num=$(bootctl get-current-slot 2>/dev/null)
        [ -n "$slot_num" ] && active_slot=$(bootctl get-suffix "$slot_num" 2>/dev/null)
    fi
    [ -z "$active_slot" ] || [ "$active_slot" = "未知" ] && active_slot=$(getprop ro.boot.slot_suffix 2>/dev/null)
    if [ -z "$active_slot" ] || [ "$active_slot" = "未知" ] && [ -r /proc/cmdline ]; then
        active_slot=$(cat /proc/cmdline | tr ' ' '\n' | grep -i 'androidboot.slot_suffix' | cut -d= -f2)
    fi
    [ -z "$active_slot" ] || [ "$active_slot" = "未知" ] && active_slot="不支持 A/B"
    root_status=$([ "$(id -u)" = "0" ] && echo "${GREEN}已获取 Root 权限${RESET}" || echo "${RED}未获取 Root 权限${RESET}")
    bb1=$(getprop gsm.version.baseband 2>/dev/null); bb2=$(getprop gsm.version.baseband2 2>/dev/null); bb3=$(getprop ro.baseband 2>/dev/null)
    baseband_list=""
    for bb in "$bb1" "$bb2" "$bb3"; do
        if [ -n "$bb" ] && [ "$bb" != "unknown" ] && [ "$bb" != "Unknown" ]; then
            case "$baseband_list" in
                *"$bb"*) ;;
                *)
                    if [ -z "$baseband_list" ]; then
                        baseband_list="$bb"
                    else
                        baseband_list="${baseband_list},${bb}"
                    fi
                    ;;
            esac
        fi
    done
    [ -z "$baseband_list" ] && baseband_list="未知"
    action_ok "信息读取完成"
}

show_info() {
    echo "${CYAN}${BOLD}═══════════════ 设备信息 ═══════════════${RESET}"
    echo "${BLUE}${BOLD}手机型号${RESET} : ${YELLOW}$device_model${RESET}"
    echo "${BLUE}${BOLD}内存总量${RESET} : ${YELLOW}$mem_gb GB${RESET}"
    echo "${BLUE}${BOLD}内部存储${RESET} : ${YELLOW}$storage${RESET}"
    echo "${BLUE}${BOLD}安卓版本${RESET} : ${YELLOW}$android${RESET}"
    echo "${BLUE}${BOLD}内核版本${RESET} : ${YELLOW}$kernel${RESET}"
    echo "${BLUE}${BOLD}当前槽位${RESET} : ${YELLOW}$active_slot${RESET}"
    echo -n "${BLUE}${BOLD}Root状态${RESET} : "; echo "$root_status"
    echo "${BLUE}${BOLD}基带版本${RESET} : ${YELLOW}$baseband_list${RESET}"
    echo "${CYAN}${BOLD}══════════════════════════════════════════${RESET}"
}

flash_partition() {
    check_root || return 1
    echo ""; echo "${MAGENTA}${BOLD}══════ 写入分区 ══════${RESET}"
    printf "${YELLOW}${BOLD}请输入分区名 (例如 boot, system, vendor): ${RESET}"; read part_name
    [ -z "$part_name" ] && { action_fail "分区名不能为空"; return 1; }

    local ab_supported=false
    if [ "$active_slot" != "不支持 A/B" ]; then
        ab_supported=true
    fi

    local target_parts=""
    if $ab_supported; then
        if echo "$part_name" | grep -qE '_(a|b)$'; then
            target_parts="$part_name"
        else
            echo "${CYAN}检测到设备支持 A/B 分区${RESET}"
            printf "${YELLOW}${BOLD}请选择要写入的槽位 [a/b/ab]: ${RESET}"; read slot_choice
            case $slot_choice in
                a) target_parts="${part_name}_a" ;;
                b) target_parts="${part_name}_b" ;;
                ab) target_parts="${part_name}_a ${part_name}_b" ;;
                *) action_fail "无效选择"; return 1 ;;
            esac
        fi
    else
        target_parts="$part_name"
    fi

    for current_part in $target_parts; do
        echo ""
        start_action "处理分区: $current_part"
        part_node=$(find_real_partition_node "$current_part")
        if [ -z "$part_node" ]; then
            action_fail "未找到分区: $current_part"
            continue
        fi
        action_ok "找到分区节点: $part_node"
        printf "${YELLOW}${BOLD}请输入镜像文件路径 (用于 $current_part): ${RESET}"; read img_path
        [ ! -f "$img_path" ] && { action_fail "文件不存在"; continue; }
        printf "${RED}${BOLD}确认写入 $current_part？(yes/no): ${RESET}"; read confirm
        if [ "$confirm" != "yes" ]; then
            action_info "已取消写入 $current_part"
            continue
        fi
        start_action "正在写入 $current_part ..."
        if dd if="$img_path" of="$part_node" bs=4M 2>&1; then
            sync
            action_ok "写入成功"
        else
            action_fail "写入失败"
        fi
    done
}

backup_partition() {
    check_root || return 1
    echo ""; echo "${MAGENTA}${BOLD}══════ 回读分区 ══════${RESET}"
    printf "${YELLOW}${BOLD}请输入分区名: ${RESET}"; read part_name
    [ -z "$part_name" ] && { action_fail "分区名不能为空"; return 1; }

    local ab_supported=false
    if [ "$active_slot" != "不支持 A/B" ]; then
        ab_supported=true
    fi

    local target_parts=""
    if $ab_supported; then
        if echo "$part_name" | grep -qE '_(a|b)$'; then
            target_parts="$part_name"
        else
            echo "${CYAN}检测到设备支持 A/B 分区${RESET}"
            printf "${YELLOW}${BOLD}请选择要回读的槽位 [a/b/ab]: ${RESET}"; read slot_choice
            case $slot_choice in
                a) target_parts="${part_name}_a" ;;
                b) target_parts="${part_name}_b" ;;
                ab) target_parts="${part_name}_a ${part_name}_b" ;;
                *) action_fail "无效选择"; return 1 ;;
            esac
        fi
    else
        target_parts="$part_name"
    fi

    for current_part in $target_parts; do
        echo ""
        start_action "处理分区: $current_part"
        part_node=$(find_real_partition_node "$current_part")
        if [ -z "$part_node" ]; then
            action_fail "未找到分区: $current_part"
            continue
        fi
        action_ok "找到分区节点: $part_node"
        local default_path="/sdcard/${current_part}_$(date +%Y%m%d_%H%M%S).img"
        printf "${YELLOW}${BOLD}保存路径 [回车默认: $default_path]: ${RESET}"; read save_path
        [ -z "$save_path" ] && save_path="$default_path"
        if [ -f "$save_path" ]; then
            action_fail "文件已存在"
            continue
        fi
        printf "${YELLOW}${BOLD}确认回读 $current_part？(y/n): ${RESET}"; read confirm
        if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
            action_info "已取消回读 $current_part"
            continue
        fi
        start_action "正在回读 $current_part ..."
        if dd if="$part_node" of="$save_path" bs=4M2>&1; then
            sync
            action_ok "回读成功"
        else
            action_fail "回读失败"
        fi
    done
}

backup_full_firmware() {
    check_root || return 1
    echo ""
    echo "${MAGENTA}${BOLD}═══════════════ 📚 字库备份📚 ═══════════════${RESET}"
    
    local BACKUP_DIR="/sdcard/Ling_backup"
    
    
    echo ""
    echo "${CYAN}${BOLD}🎀 是否需要压缩备份文件？ 🎀${RESET}"
    echo "  1. 不压缩"
    echo "  2. 压缩整个文件夹"
    echo "  3. 每个分区压缩"
    echo -n "${YELLOW}${BOLD}请选择 : ${RESET}"
    read compress_choice
    
    local COMPRESS_MODE="none"
    local COMPRESS_LEVEL=1  
    case $compress_choice in
        2) COMPRESS_MODE="folder" ;;
        3) COMPRESS_MODE="single" ;;
        *) COMPRESS_MODE="none" ;;
    esac
    
    if [ "$COMPRESS_MODE" != "none" ] && ! command -v gzip >/dev/null 2>&1; then
        action_fail "哎呀，系统里没有 gzip 命令，无法压缩呢~ 将使用不压缩模式。"
        COMPRESS_MODE="none"
    fi
    
    case $COMPRESS_MODE in
        none) action_info "采用不压缩模式，备份为 .img 文件~" ;;
        folder) action_info "采用文件夹压缩模式，备份完成后将整个文件夹打包为 .tar.gz ~" ;;
        single) action_info "采用单分区压缩模式，每个分区直接压缩为 .img.gz ~" ;;
    esac
    echo ""
    
    
    action_info "识别数据分区…… 喵~ 🔍"
    
    local data_patterns="userdata data user_data sddata sda sdb sdc sda1 sda2 sda3"
    local data_partitions=""
    
    for base in /dev/block/by-name /dev/block/bootdevice/by-name /dev/block/platform/*/by-name; do
        if [ -d "$base" ]; then
            for pattern in $data_patterns; do
                for suffix in "" "_a" "_b"; do
                    local part_name="${pattern}${suffix}"
                    if [ -e "$base/$part_name" ]; then
                        data_partitions="$data_partitions $part_name"
                    fi
                done
            done
        fi
    done
    
    if command -v blkid >/dev/null 2>&1; then
        local fs_parts=$(blkid 2>/dev/null | grep -E 'TYPE="(ext4|f2fs)"' | grep -E 'userdata|data' | cut -d: -f1)
        for part in $fs_parts; do
            local part_name=$(basename "$part" 2>/dev/null)
            [ -n "$part_name" ] && data_partitions="$data_partitions $part_name"
        done
    fi
    
    data_partitions=$(echo "$data_partitions" | tr ' ' '\n' | sort -u | tr '\n' ' ')
    
    local cache_partitions=""
    for base in /dev/block/by-name /dev/block/bootdevice/by-name; do
        [ -d "$base" ] || continue
        for suffix in "" "_a" "_b"; do
            if [ -e "$base/cache${suffix}" ]; then
                cache_partitions="$cache_partitions cache${suffix}"
            fi
            if [ -e "$base/metadata${suffix}" ]; then
                cache_partitions="$cache_partitions metadata${suffix}"
            fi
        done
    done
    
    local dynamic_partitions=""
    for base in /dev/block/by-name /dev/block/bootdevice/by-name; do
        [ -d "$base" ] || continue
        for suffix in "" "_a" "_b"; do
            if [ -e "$base/super${suffix}" ]; then
                dynamic_partitions="$dynamic_partitions super${suffix}"
            fi
        done
    done
    
    echo ""
    echo "${CYAN}${BOLD}🔍 自动识别的分区:${RESET}"
    echo "  📀 数据分区: ${data_partitions:-未识别}"
    echo "  🗄️ 缓存分区: ${cache_partitions:-未识别}"
    echo "  💿 动态分区: ${dynamic_partitions:-未识别}"
    echo ""
    
    local EXCLUDE_LIST=""
    for part in $data_partitions; do EXCLUDE_LIST="$EXCLUDE_LIST $part"; done
    for part in $cache_partitions; do EXCLUDE_LIST="$EXCLUDE_LIST $part"; done
    EXCLUDE_LIST="$EXCLUDE_LIST sdcard "
    
    echo "${CYAN}${BOLD}🚫 将排除以下分区:${RESET} ${YELLOW}$EXCLUDE_LIST${RESET}"
    echo ""
    
   
    local all_parts=""
    for base in /dev/block/by-name /dev/block/bootdevice/by-name /dev/block/platform/*/by-name; do
        if [ -d "$base" ]; then
            all_parts=$(ls "$base" 2>/dev/null | grep -v "^$")
            break
        fi
    done
    
    if [ -z "$all_parts" ]; then
        action_fail "无法读取分区列表... 嘤嘤嘤"
        return 1
    fi
    
    local part_list=""
    for part in $all_parts; do
        local excluded=0
        for e in $EXCLUDE_LIST; do
            if [ "$part" = "$e" ]; then
                excluded=1
                break
            fi
        done
        if [ $excluded -eq 0 ]; then
            part_list="$part_list $part"
        fi
    done
    
    local total=$(echo "$part_list" | wc -w)
    if [ $total -eq 0 ]; then
        action_fail "没有可备份的分区... 怎么回事嘛~"
        return 1
    fi
    
    action_ok "共找到 $total 个分区需要备份 ✨"
    echo "📋 待备份分区: $part_list"
    echo ""
    
   
    mkdir -p "$BACKUP_DIR" 2>/dev/null
    if [ ! -d "$BACKUP_DIR" ]; then
        action_fail "无法创建备份目录... 权限不够吗？"
        return 1
    fi
    
    local avail_kb=$(df -k "$BACKUP_DIR" 2>/dev/null | tail -1 | awk '{print $4}')
    if [ -n "$avail_kb" ] && [ "$avail_kb" -gt 0 ] 2>/dev/null; then
        local avail_gb=$((avail_kb / 1024 / 1024))
        action_info "可用空间: ${avail_gb}GB 💾"
        if [ $avail_gb -lt 2 ]; then
            action_fail "可用空间不足2GB，请确保有足够空间哟~"
            return 1
        fi
    fi
    
    echo ""
    printf "${YELLOW}${BOLD}🎀 是否开始备份 $total 个分区？(y/n): ${RESET}"; read confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        action_info "已取消备份~ 下次再来玩哦~"
        return 1
    fi
    
    echo ""
    action_info "开始备份啦，请稍等…… ✨"
    echo ""
    
    local SUCCESS_LIST=""
    local FAIL_LIST=""
    local CURRENT=0
    
    
    for part in $part_list; do
        CURRENT=$((CURRENT + 1))
        
        local node=$(find_real_partition_node "$part")
        if [ -z "$node" ]; then
            echo -e "${RED}[$CURRENT/$total]${RESET} ❌ 备份失败: ${YELLOW}$part${RESET} - 无法找到分区节点 呜~"
            FAIL_LIST="$FAIL_LIST $part"
            continue
        fi
        
        local output=""
        if [ "$COMPRESS_MODE" = "single" ]; then
            output="$BACKUP_DIR/${part}.img.gz"
        else
            output="$BACKUP_DIR/${part}.img"
        fi
        
        echo -e "${CYAN}[$CURRENT/$total]${RESET} 🚀 开始备份: ${YELLOW}$part${RESET}"
        echo -e "${CYAN}[$CURRENT/$total]${RESET} 📍 使用节点: ${YELLOW}$node${RESET}"
        
        local size=$(get_partition_size_bytes "$node" 2>/dev/null)
        local size_str=$(format_size "$size")
        echo -e "${CYAN}[$CURRENT/$total]${RESET} 📊 分区大小: ${YELLOW}$size_str${RESET}"
        
        local start_time=$(date +%s)
        local backup_ok=false
        
        if [ "$COMPRESS_MODE" = "single" ]; then
            
            if dd if="$node" bs=4M 2>/dev/null | gzip -c -$COMPRESS_LEVEL > "$output"; then
                backup_ok=true
            fi
        else
            
            if dd if="$node" of="$output" bs=4M 2>/dev/null; then
                backup_ok=true
            fi
        fi
        
        if $backup_ok; then
            sync
            local end_time=$(date +%s)
            local elapsed=$((end_time - start_time))
            local actual_size=$(stat -c%s "$output" 2>/dev/null)
            local actual_str=$(format_size "$actual_size")
            echo -e "${GREEN}[$CURRENT/$total]${RESET} ✅ 备份成功: ${YELLOW}$part${RESET} (${actual_str})  ⏱️ ${elapsed}s 喵~"
            SUCCESS_LIST="$SUCCESS_LIST $part"
        else
            echo -e "${RED}[$CURRENT/$total]${RESET} ❌ 备份失败: ${YELLOW}$part${RESET} 呜~"
            FAIL_LIST="$FAIL_LIST $part"
            rm -f "$output" 2>/dev/null
        fi
        echo ""
    done
    
    
    if [ "$COMPRESS_MODE" = "folder" ] && [ -d "$BACKUP_DIR" ]; then
        action_info "正在打包压缩整个备份文件夹…… 请稍等~"
        local PARENT_DIR=$(dirname "$BACKUP_DIR")
        local FOLDER_NAME=$(basename "$BACKUP_DIR")
        local ARCHIVE_PATH="$PARENT_DIR/${FOLDER_NAME}_$(date +%Y%m%d_%H%M%S).tar.gz"
        
       
        (cd "$PARENT_DIR" && tar -czf "$ARCHIVE_PATH" "$FOLDER_NAME" 2>/dev/null)
        if [ $? -eq 0 ] && [ -f "$ARCHIVE_PATH" ]; then
            action_ok "文件夹压缩成功: $ARCHIVE_PATH"
           
            printf "${YELLOW}${BOLD}是否删除原始备份文件夹（以节省空间）？(y/n): ${RESET}"; read del_confirm
            if [ "$del_confirm" = "y" ] || [ "$del_confirm" = "Y" ]; then
                rm -rf "$BACKUP_DIR"
                action_info "原始文件夹已删除，只剩下压缩包啦~"
                BACKUP_DIR="$ARCHIVE_PATH"  
            fi
        else
            action_fail "文件夹压缩失败，请检查 tar 命令是否可用。保留原始文件夹。"
        fi
    fi
    
    
    local success_count=$(echo "$SUCCESS_LIST" | wc -w)
    local fail_count=$(echo "$FAIL_LIST" | wc -w)
    
    
    local report_file=""
    if [ "$COMPRESS_MODE" = "folder" ] && [ -f "$BACKUP_DIR" ]; then
      
        report_file="$(dirname "$BACKUP_DIR")/备份报告_$(date +%Y%m%d_%H%M%S).txt"
    else
        report_file="$BACKUP_DIR/备份报告.txt"
    fi
    
    {
        echo "========================================="
        echo "          Ling-tool 备份报告 ✨"
        echo "========================================="
        echo "备份时间: $(date '+%Y-%m-%d %H:%M:%S')"
        echo "设备型号: $device_model"
        echo "Android版本: $android"
        echo "内核版本: $kernel"
        echo "当前槽位: $active_slot"
        echo ""
        case $COMPRESS_MODE in
            none) echo "  - 压缩: 未启用（原始 .img）" ;;
            single) echo "  - 压缩: 单分区压缩（.img.gz）" ;;
            folder) echo "  - 压缩: 文件夹整体压缩（.tar.gz）" ;;
        esac
        echo ""
        echo "自动识别的排除分区:"
        echo "  - 数据分区: ${data_partitions:-无}"
        echo "  - 缓存分区: ${cache_partitions:-无}"
        echo "  - 动态分区: ${dynamic_partitions:-无}"
        echo ""
        echo "备份结果:"
        echo "  - 总分区数: $total"
        echo "  - 成功备份: $success_count ✅"
        echo "  - 备份失败: $fail_count ❌"
        echo ""
        if [ $success_count -gt 0 ]; then
            echo "成功备份的分区:"
            for s in $SUCCESS_LIST; do
                if [ "$COMPRESS_MODE" = "folder" ] && [ ! -d "$BACKUP_DIR" ]; then
                    echo "  - $s (已包含在压缩包中)"
                else
                    local file=""
                    if [ "$COMPRESS_MODE" = "single" ]; then
                        file="$BACKUP_DIR/${s}.img.gz"
                    else
                        file="$BACKUP_DIR/${s}.img"
                    fi
                    if [ -f "$file" ]; then
                        local size=$(stat -c%s "$file" 2>/dev/null)
                        echo "  - $s ($(format_size $size))"
                    else
                        echo "  - $s"
                    fi
                fi
            done
        fi
        if [ $fail_count -gt 0 ]; then
            echo ""
            echo "备份失败的分区:"
            for f in $FAIL_LIST; do
                echo "  - $f"
            done
        fi
        echo ""
        echo "备份位置: $BACKUP_DIR"
        if [ "$COMPRESS_MODE" = "folder" ] && [ -f "$BACKUP_DIR" ]; then
            local archive_size=$(stat -c%s "$BACKUP_DIR" 2>/dev/null)
            echo "压缩包大小: $(format_size $archive_size)"
        else
            local total_size=0
            for f in "$BACKUP_DIR"/*.img*; do
                if [ -f "$f" ]; then
                    total_size=$((total_size + $(stat -c%s "$f" 2>/dev/null || echo 0)))
                fi
            done
            echo "备份总大小: $(format_size $total_size)"
        fi
        echo "========================================="
        echo "✨ 备份完成啦！感谢使用 Ling-tools 喵~ ✨"
    } > "$report_file"
    
    echo ""
    echo "${GREEN}${BOLD}═══════════════ 🎉 备份完成啦 🎉 ═══════════════${RESET}"
    action_ok "成功备份: $success_count 个分区 ✨"
    if [ $fail_count -gt 0 ]; then
        action_fail "失败分区: $fail_count 个 💔"
        echo "📋 失败分区列表:"
        for f in $FAIL_LIST; do
            echo "  - $f"
        done
    fi
    action_ok "备份报告已生成: $report_file 📄"
    action_info "备份位置: $BACKUP_DIR 📁"
    echo ""
    echo "🎀 温馨提示 ~ 喵~ 🎀"
    if [ "$COMPRESS_MODE" = "single" ]; then
        echo "  1. 压缩文件为 .img.gz，解压后可用 gunzip 命令，或直接刷写（某些工具支持）。"
        echo "  2. 请及时将备份文件夹复制到电脑 💻"
    elif [ "$COMPRESS_MODE" = "folder" ]; then
        echo "  1. 压缩包内包含所有分区镜像，请妥善保管。"
        echo "  2. 如需恢复，请先解压 tar -xzf 文件名.tar.gz"
    else
        echo "  1. 备份文件为原始镜像，可直接刷写 💿"
        echo "  2. 请及时将整个 ${BACKUP_DIR##*/} 文件夹复制到电脑 💻"
    fi
    echo "  3. 记得好好保管备份文件哦~ 下次见~"
}
enable_adb() {
    start_action "正在开启 USB 调试……"
    if command -v settings >/dev/null 2>&1; then
        settings put global adb_enabled 1
        action_ok "USB调试已开启"
    else
        action_fail "开启失败"
    fi
}

disable_adb() {
    start_action "正在关闭 USB 调试……"
    if command -v settings >/dev/null 2>&1; then
        settings put global adb_enabled 0
        action_ok "USB调试已关闭"
    else
        action_fail "关闭失败"
    fi
}

reboot_fastboot() {
    echo ""
    action_info "即将重启到引导模式"
    printf "${YELLOW}${BOLD}确认重启？(y/n): ${RESET}"; read confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        start_action "正在重启……"
        reboot bootloader
    else
        action_info "已取消"
    fi
}

show_menu() {
    echo ""
    echo "${MAGENTA}${BOLD}═══════════════ 功能菜单 ═══════════════${RESET}"
    echo "${GREEN}${BOLD} 1.${RESET} 写入分区"
    echo "${GREEN}${BOLD} 2.${RESET} 回读分区"
    echo "${GREEN}${BOLD} 3.${RESET} 字库备份"
    echo "${GREEN}${BOLD} 4.${RESET} 开启调试"
    echo "${GREEN}${BOLD} 5.${RESET} 关闭调试"
    echo "${GREEN}${BOLD} 6.${RESET} 引导模式"
    echo "${GREEN}${BOLD} 7.${RESET} 退出脚本"
    echo "${MAGENTA}${BOLD}════════════════════════════════════════${RESET}"
    echo -n "${BOLD}请选择操作 [1-7]: ${RESET}"
}

menu_loop() {
    while true; do
        show_menu
        read choice
        case $choice in
            1) flash_partition ;;
            2) backup_partition ;;
            3) backup_full_firmware ;;
            4) enable_adb ;;
            5) disable_adb ;;
            6) reboot_fastboot ;;
            7) action_ok "感谢使用 Ling-tools！再见~"; exit 0 ;;
            *) action_fail "无效选项，请重新输入"; sleep 1 ;;
        esac
        echo ""
        printf "${YELLOW}按回车键继续...${RESET}"
        read dummy
    done
}

main() {
    show_disclaimer
    read ans
    case $ans in
        n|N) echo "${GREEN}已退出。${RESET}"; exit 0 ;;
        y|Y) ;;
        *) echo "${RED}无效输入，已退出。${RESET}"; exit 1 ;;
    esac
    boot_animation
    show_logo
    get_device_info
    show_info
    echo ""
    printf "${BOLD}是否进入功能菜单？(y/n): ${RESET}"
    read ans
    case $ans in
        y|Y) menu_loop ;;
        *) action_ok "直接退出。" ; exit 0 ;;
    esac
}

main