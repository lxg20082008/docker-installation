#!/bin/bash
set -e

# ===== ⚙️ 参数配置 =====
AUTO_MODE=false
DRY_RUN=false
LOG_FILE="/var/log/docker-setup.log"

# ===== 🎨 工具函数 =====
info() { echo -e "\033[1;34m[INFO]\033[0m $1"; }
success() { echo -e "\033[1;32m[SUCCESS]\033[0m $1"; }
error() { echo -e "\033[1;31m[ERROR]\033[0m $1"; }
warning() { echo -e "\033[1;33m[WARNING]\033[0m $1"; }

# ===== 📝 日志函数 =====
log() {
    local message="$(date '+%Y-%m-%d %H:%M:%S') [LOG] $1"
    if [ "$DRY_RUN" = true ]; then
        echo "[DRY-RUN] $message" | tee -a "$LOG_FILE"
    else
        echo "$message" | tee -a "$LOG_FILE"
    fi
}

# ===== 🔧 安全命令执行 =====
run_cmd() {
    local cmd="$1"
    local desc="$2"
    
    log "执行: $desc"
    if [ "$DRY_RUN" = true ]; then
        echo "🔍 模拟执行: $cmd"
        return 0
    else
        # 创建临时文件来捕获输出
        local temp_file
        temp_file=$(mktemp)
        
        # 检查timeout命令是否可用
        if ! command -v timeout >/dev/null 2>&1; then
            warning "timeout命令不可用，将直接执行命令（无超时保护）"
            # 直接执行命令
            bash -c "$cmd" > "$temp_file" 2>&1
        else
            # 执行命令，捕获所有输出，设置超时避免无限期等待
            timeout 300 bash -c "$cmd" > "$temp_file" 2>&1
        fi
        
        local exit_code=$?
        local output
        output=$(cat "$temp_file")
        rm -f "$temp_file"
        
        # 检查超时（timeout返回124表示超时）
        if [ $exit_code -eq 124 ]; then
            log "⏰ 超时: $desc (命令执行超过5分钟)"
            if [ -n "$output" ]; then
                local truncated_output
                truncated_output=$(echo "$output" | tail -20)
                log "最后输出: $truncated_output"
            fi
            return 1
        elif [ $exit_code -eq 0 ]; then
            log "✅ 成功: $desc"
            return 0
        else
            log "❌ 失败: $desc"
            # 记录错误输出到日志
            if [ -n "$output" ]; then
                # 限制错误输出的长度，避免日志过大
                local truncated_output
                truncated_output=$(echo "$output" | head -20)
                log "错误输出: $truncated_output"
            fi
            return 1
        fi
    fi
}

# ===== 🔍 系统检查 =====
check_system() {
    if [ ! -f /etc/os-release ]; then
        error "无法检测操作系统"
        exit 1
    fi
    
    source /etc/os-release
    if [ "$ID" != "ubuntu" ]; then
        error "此脚本仅适用于 Ubuntu 系统，当前系统: $ID"
        exit 1
    fi
    
    # 检查是否安装了 bc (用于浮点数计算)
    if ! command -v bc >/dev/null 2>&1; then
        info "安装 bc 计算工具..."
        sudo apt update >/dev/null 2>&1 && sudo apt install -y bc >/dev/null 2>&1
    fi
    
    info "检测到系统: $PRETTY_NAME"
}

# ===== 📦 环境准备 =====
prepare_env() {
    info "更新系统并安装依赖..."
    
    # 检查是否设置了SKIP_APT_UPDATE环境变量
    if [ -n "$SKIP_APT_UPDATE" ] && [ "$SKIP_APT_UPDATE" = "true" ]; then
        info "跳过GPG密钥检查（用户确认已手动执行系统更新）"
    else
        # 先检查并添加缺失的GPG密钥，避免apt update因密钥缺失而失败
        add_missing_gpg_keys
    fi
    
    # 检查APT锁是否被占用
    info "检查APT锁状态..."
    if [ -f /var/lib/apt/lists/lock ] || [ -f /var/lib/dpkg/lock ] || [ -f /var/lib/dpkg/lock-frontend ]; then
        warning "检测到APT锁文件，尝试释放..."
        sudo rm -f /var/lib/apt/lists/lock /var/lib/dpkg/lock /var/lib/dpkg/lock-frontend 2>/dev/null || true
        sleep 2
    fi
    
    # 检查是否设置了SKIP_APT_UPDATE环境变量
    if [ -n "$SKIP_APT_UPDATE" ] && [ "$SKIP_APT_UPDATE" = "true" ]; then
        info "跳过 apt-get update（用户确认已手动执行系统更新）"
    else
        # 在某些网络环境下，apt-get update 可能会失败或超时
        # 提供选项让用户选择是否让脚本自动执行，或者手动执行
        info "准备更新系统软件包列表..."
        
        if [ "$AUTO_MODE" = false ]; then
            echo ""
            echo "⚠️  注意：在某些网络环境下，apt-get update 可能会失败或超时"
            echo "💡 建议："
            echo "  1. 让脚本自动尝试执行 apt-get update（可能失败）"
            echo "  2. 手动执行系统更新后继续"
            echo "  3. 跳过系统更新直接安装Docker（不推荐）"
            echo ""
            echo "请选择操作："
            echo "  1) 让脚本自动执行 apt-get update"
            echo "  2) 我已手动执行过系统更新，跳过此步骤"
            echo "  3) 退出脚本，手动执行系统更新后再运行"
            echo ""
            read -p "请输入选项编号 (1/2/3): " -n 1 -r
            echo
            
            case $REPLY in
                1)
                    info "脚本将自动执行 apt-get update..."
                    ;;
                2)
                    info "跳过 apt-get update，假设系统已更新..."
                    # 设置标志，跳过apt-get update
                    local skip_apt_update=true
                    ;;
                3)
                    info "退出脚本，请手动执行以下命令后重新运行脚本："
                    echo "  sudo apt-get update"
                    echo "  sudo apt-get upgrade -y"
                    exit 0
                    ;;
                *)
                    error "无效选项，默认选择自动执行 apt-get update"
                    ;;
            esac
        else
            info "自动模式下，脚本将尝试执行 apt-get update..."
        fi
        
        # 如果没有设置跳过标志，执行apt-get update
        if [ -z "$skip_apt_update" ] || [ "$skip_apt_update" != "true" ]; then
            info "运行apt-get update..."
            
            # 使用timeout限制执行时间，避免无限期等待
            local update_output
            local update_exit
            
            # 检查timeout命令是否可用
            if command -v timeout >/dev/null 2>&1; then
                info "使用timeout限制apt-get update执行时间（60秒）..."
                update_output=$(timeout 60 sudo DEBIAN_FRONTEND=noninteractive apt-get update 2>&1)
                update_exit=$?
                
                # 检查是否超时
                if [ $update_exit -eq 124 ]; then
                    error "apt-get update 超时（60秒），可能被挂起"
                    log "apt-get update 最后输出: $(echo "$update_output" | tail -10)"
                    
                    # 提供手动更新的建议
                    echo ""
                    echo "⏰ apt-get update 命令超时，可能的原因："
                    echo "  1. 网络连接缓慢"
                    echo "  2. 镜像源响应慢"
                    echo "  3. 系统资源不足"
                    echo ""
                    echo "💡 建议手动执行："
                    echo "  sudo apt-get update"
                    echo ""
                    
                    # 交互式提示
                    if [ "$AUTO_MODE" = false ]; then
                        echo "❓ 是否希望脚本跳过apt-get update，继续尝试安装Docker？"
                        echo "   (注意：如果APT更新失败，Docker安装可能会失败)"
                        read -p "   跳过apt-get update并继续？(y/N): " -n 1 -r
                        echo
                        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
                            echo "脚本已退出。请手动运行 'sudo apt-get update' 后重新运行脚本。"
                            exit 1
                        else
                            warning "跳过apt-get update，继续尝试安装Docker..."
                            # 设置标志，跳过后续的apt-get update
                            local skip_apt_update_after_timeout=true
                        fi
                    else
                        warning "自动模式下跳过apt-get update，继续尝试安装Docker..."
                        local skip_apt_update_after_timeout=true
                    fi
                fi
            else
                # 没有timeout命令，直接执行
                info "timeout命令不可用，直接执行apt-get update..."
                update_output=$(sudo DEBIAN_FRONTEND=noninteractive apt-get update 2>&1)
                update_exit=$?
            fi
            
            # 如果没有设置超时后跳过标志，检查执行结果
            if [ -z "$skip_apt_update_after_timeout" ] || [ "$skip_apt_update_after_timeout" != "true" ]; then
                if [ $update_exit -eq 0 ]; then
                    success "apt-get update 成功"
                    log "apt-get update 输出: $(echo "$update_output" | tail -5)"
                elif [ $update_exit -ne 124 ]; then  # 如果不是超时错误
                    error "apt-get update 失败，退出码: $update_exit"
                    log "apt-get update 错误输出: $(echo "$update_output" | head -20)"
                    
                    # 尝试修复可能的GPG密钥问题
                    warning "尝试修复GPG密钥问题..."
                    sudo rm -f /etc/apt/trusted.gpg.d/*.gpg 2>/dev/null || true
                    sudo rm -f /etc/apt/trusted.gpg 2>/dev/null || true
                    sudo apt-key update 2>/dev/null || true
                    
                    # 再次尝试
                    info "再次尝试apt-get update..."
                    run_cmd "sudo DEBIAN_FRONTEND=noninteractive apt-get update -y" "更新软件包列表（第二次尝试）"
                    
                    # 如果仍然失败，提供交互式选项
                    if [ $? -ne 0 ]; then
                        error "apt-get update 仍然失败，系统APT源可能有问题"
                        echo ""
                        echo "⚠️  APT更新失败，可能的原因："
                        echo "  1. 网络连接问题"
                        echo "  2. DNS解析问题"
                        echo "  3. APT源配置错误"
                        echo "  4. 系统时间不正确"
                        echo "  5. GPG密钥问题"
                        echo ""
                        echo "📋 请尝试以下命令手动修复："
                        echo "  sudo rm -f /var/lib/apt/lists/lock /var/lib/dpkg/lock"
                        echo "  sudo apt-get clean"
                        echo "  sudo apt-get update --fix-missing"
                        echo ""
                        
                        # 交互式提示
                        if [ "$AUTO_MODE" = false ]; then
                            echo "❓ 是否希望脚本继续尝试安装Docker？"
                            echo "   (注意：如果APT更新失败，Docker安装可能会失败)"
                            read -p "   继续安装？(y/N): " -n 1 -r
                            echo
                            if [[ ! $REPLY =~ ^[Yy]$ ]]; then
                                echo "脚本已退出。请手动修复APT问题后重新运行脚本。"
                                exit 1
                            else
                                warning "继续尝试安装Docker，但可能会失败..."
                            fi
                        else
                            warning "自动模式下继续尝试安装Docker，但可能会失败..."
                        fi
                    fi
                fi
            fi
        else
            info "已跳过 apt-get update，假设系统已更新"
        fi
    fi
    
    run_cmd "sudo apt-get upgrade -y" "升级系统软件包"
    run_cmd "sudo apt-get install -y ca-certificates curl gnupg lsb-release software-properties-common" "安装基础依赖"
}

# ===== 🇨🇳 国内系统镜像源配置 =====
setup_system_mirror() {
    if [ "$DRY_RUN" = true ]; then
        echo "  - 显示镜像源选择菜单"
        return 0
    fi
    
    info "请选择系统镜像源："
    select mirror_opt in \
        "清华源 (tuna)" \
        "阿里云" \
        "华为云" \
        "中科大" \
        "网易" \
        "自动选择最快系统源" \
        "跳过系统源切换"
    do
        case $REPLY in
            1) setup_tsinghua_mirror ;;
            2) setup_aliyun_mirror ;;
            3) setup_huawei_mirror ;;
            4) setup_ustc_mirror ;;
            5) setup_163_mirror ;;
            6) setup_fastest_system_mirror ;;
            7) 
                info "跳过系统镜像源切换"
                return 0
                ;;
            *) error "无效选择，请重新选择" ;;
        esac
        break
    done
}

# ===== 🏫 清华源 =====
setup_tsinghua_mirror() {
    info "配置清华镜像源..."
    configure_system_mirror "https://mirrors.tuna.tsinghua.edu.cn" "tuna"
}

# ===== ☁️ 阿里云 =====
setup_aliyun_mirror() {
    info "配置阿里云镜像源..."
    configure_system_mirror "https://mirrors.aliyun.com" "aliyun"
}

# ===== ☁️ 华为云 =====
setup_huawei_mirror() {
    info "配置华为云镜像源..."
    configure_system_mirror "https://repo.huaweicloud.com/ubuntu" "huawei"
}

# ===== 🎓 中科大 =====
setup_ustc_mirror() {
    info "配置中科大镜像源..."
    configure_system_mirror "https://mirrors.ustc.edu.cn" "ustc"
}

# ===== 🐟 网易 =====
setup_163_mirror() {
    info "配置网易镜像源..."
    configure_system_mirror "https://mirrors.163.com" "163"
}

# ===== 🚀 自动选择最快系统源 =====
setup_fastest_system_mirror() {
    if [ "$DRY_RUN" = true ]; then
        echo "  - 测试各镜像源速度并选择最快的"
        return 0
    fi
    
    info "测试系统镜像源速度..."
    
    declare -A system_mirrors=(
        ["清华源"]="https://mirrors.tuna.tsinghua.edu.cn"
        ["阿里云"]="https://mirrors.aliyun.com" 
        ["华为云"]="https://repo.huaweicloud.com/ubuntu"
        ["中科大"]="https://mirrors.ustc.edu.cn"
        ["网易"]="https://mirrors.163.com"
    )
    
    local fastest_mirror=""
    local fastest_name=""
    local min_time=999.0
    
    for mirror_name in "${!system_mirrors[@]}"; do
        local mirror_url="${system_mirrors[$mirror_name]}"
        info "测试 $mirror_name ..."
        
        local total_time=0
        local valid_tests=0
        
        # 测试具体的Ubuntu路径，更贴近实际使用场景
        local test_path="$mirror_url/ubuntu/dists/$(lsb_release -cs)/Release"
        
        for i in {1..2}; do
            local time_ms
            time_ms=$(curl -o /dev/null -s -w "%{time_total}\n" --connect-timeout 5 \
                     "$test_path" 2>/dev/null || echo "999.0")
            
            if [[ $time_ms =~ ^[0-9]+\.?[0-9]*$ ]] && (( $(echo "$time_ms < 10" | bc -l) )); then
                total_time=$(echo "$total_time + $time_ms" | bc -l)
                ((valid_tests++))
            fi
            sleep 0.5
        done
        
        if [ $valid_tests -gt 0 ]; then
            local avg_time=$(echo "scale=3; $total_time / $valid_tests" | bc -l)
            echo "  $mirror_name 平均响应时间: ${avg_time}s"
            
            if (( $(echo "$avg_time < $min_time" | bc -l) )); then
                min_time=$avg_time
                fastest_mirror="${system_mirrors[$mirror_name]}"
                fastest_name=$mirror_name
            fi
        fi
    done
    
    if [ -n "$fastest_mirror" ]; then
        success "选择最快的系统镜像源: $fastest_name (响应时间: ${min_time}s)"
        configure_system_mirror "$fastest_mirror" "$fastest_name"
    else
        error "所有系统镜像源测试失败，使用默认清华源"
        setup_tsinghua_mirror
    fi
}

# ===== 🔧 添加缺失的GPG密钥 =====
add_missing_gpg_keys() {
    info "检查并添加缺失的GPG密钥..."
    
    # 创建密钥目录
    run_cmd "sudo install -m 0755 -d /etc/apt/keyrings 2>/dev/null || true" "确保密钥目录存在"
    
    # 检查并添加Docker GPG密钥
    # 即使文件存在，也可能密钥不正确，所以先删除再重新下载
    info "添加Docker官方GPG密钥..."
    run_cmd "sudo rm -f /etc/apt/keyrings/docker.gpg 2>/dev/null || true" "删除旧的Docker GPG密钥"
    run_cmd "curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg" "下载Docker官方GPG密钥"
    run_cmd "sudo chmod a+r /etc/apt/keyrings/docker.gpg" "设置密钥权限"
    
    # 添加特定的缺失密钥（使用更可靠的方法）
    info "添加缺失的Docker GPG密钥..."
    # 先删除旧文件，避免curl被挂起
    run_cmd "sudo rm -f /etc/apt/keyrings/docker-extra.gpg 2>/dev/null || true" "删除旧的额外Docker密钥"
    
    # 使用curl直接下载密钥，避免apt-key adv可能被挂起的问题
    # 使用--fail参数让curl在HTTP错误时失败，避免管道阻塞
    run_cmd "sudo curl -fsSL --fail https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x7EA0A9C3F273FCD8 2>/dev/null | sudo gpg --dearmor -o /etc/apt/keyrings/docker-extra.gpg 2>/dev/null || true" "下载缺失的Docker密钥"
    
    # 如果下载成功，添加到APT信任
    if [ -f /etc/apt/keyrings/docker-extra.gpg ] && [ -s /etc/apt/keyrings/docker-extra.gpg ]; then
        run_cmd "sudo chmod a+r /etc/apt/keyrings/docker-extra.gpg" "设置额外密钥权限"
        
        # 同时复制到/etc/apt/trusted.gpg.d/目录，确保APT能识别
        run_cmd "sudo cp /etc/apt/keyrings/docker-extra.gpg /etc/apt/trusted.gpg.d/docker-extra.gpg 2>/dev/null || true" "复制密钥到APT信任目录"
        run_cmd "sudo chmod a+r /etc/apt/trusted.gpg.d/docker-extra.gpg 2>/dev/null || true" "设置信任目录密钥权限"
        
        info "缺失的Docker密钥已添加"
    else
        warning "无法下载缺失的Docker密钥，尝试备用方法..."
        # 尝试使用apt-key adv作为备用方法
        run_cmd "sudo apt-key adv --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys 7EA0A9C3F273FCD8 2>/dev/null || true" "备用方法添加缺失的Docker密钥"
    fi
    
    # 添加Cloudflared缺失的密钥
    info "添加缺失的Cloudflared GPG密钥..."
    # 先删除旧文件，避免curl被挂起
    run_cmd "sudo rm -f /etc/apt/keyrings/cloudflared-extra1.gpg 2>/dev/null || true" "删除旧的Cloudflared密钥1"
    run_cmd "sudo rm -f /etc/apt/keyrings/cloudflared-extra2.gpg 2>/dev/null || true" "删除旧的Cloudflared密钥2"
    
    # 使用curl直接下载密钥，避免apt-key adv可能被挂起的问题
    # 使用--fail参数让curl在HTTP错误时失败，避免管道阻塞
    run_cmd "sudo curl -fsSL --fail https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x254B391D8CACCBF8 2>/dev/null | sudo gpg --dearmor -o /etc/apt/keyrings/cloudflared-extra1.gpg 2>/dev/null || true" "下载缺失的Cloudflared密钥1"
    run_cmd "sudo curl -fsSL --fail https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x8A682D308D4E5E73 2>/dev/null | sudo gpg --dearmor -o /etc/apt/keyrings/cloudflared-extra2.gpg 2>/dev/null || true" "下载缺失的Cloudflared密钥2"
    
    # 如果下载成功，添加到APT信任
    if [ -f /etc/apt/keyrings/cloudflared-extra1.gpg ] && [ -s /etc/apt/keyrings/cloudflared-extra1.gpg ]; then
        run_cmd "sudo cp /etc/apt/keyrings/cloudflared-extra1.gpg /etc/apt/trusted.gpg.d/cloudflared-extra1.gpg 2>/dev/null || true" "复制Cloudflared密钥1"
    fi
    if [ -f /etc/apt/keyrings/cloudflared-extra2.gpg ] && [ -s /etc/apt/keyrings/cloudflared-extra2.gpg ]; then
        run_cmd "sudo cp /etc/apt/keyrings/cloudflared-extra2.gpg /etc/apt/trusted.gpg.d/cloudflared-extra2.gpg 2>/dev/null || true" "复制Cloudflared密钥2"
    fi
    
    # 检查Cloudflared GPG密钥（如果已添加仓库）
    local has_cloudflare_repo=false
    
    # 检查/etc/apt/sources.list
    if [ -f /etc/apt/sources.list ] && grep -q "cloudflare" /etc/apt/sources.list 2>/dev/null; then
        has_cloudflare_repo=true
    fi
    
    # 检查/etc/apt/sources.list.d/目录下的文件
    if [ -d /etc/apt/sources.list.d ] && [ -n "$(ls -A /etc/apt/sources.list.d/ 2>/dev/null)" ]; then
        for file in /etc/apt/sources.list.d/*; do
            if [ -f "$file" ] && grep -q "cloudflare" "$file" 2>/dev/null; then
                has_cloudflare_repo=true
                break
            fi
        done
    fi
    
    if [ "$has_cloudflare_repo" = true ]; then
        if ! [ -f /etc/apt/keyrings/cloudflared.gpg ]; then
            info "添加Cloudflared GPG密钥..."
            run_cmd "curl -fsSL https://pkg.cloudflare.com/cloudflared.gpg | sudo gpg --dearmor -o /etc/apt/keyrings/cloudflared.gpg" "下载Cloudflared GPG密钥"
            run_cmd "sudo chmod a+r /etc/apt/keyrings/cloudflared.gpg" "设置密钥权限"
        else
            info "Cloudflared GPG密钥已存在"
        fi
    fi
    
    # 添加Docker镜像源的GPG密钥（针对国内镜像）
    local docker_mirror_gpg_added=false
    
    # 检查清华镜像源的Docker仓库
    if grep -q "mirrors.tuna.tsinghua.edu.cn/docker-ce" /etc/apt/sources.list.d/* 2>/dev/null || grep -q "mirrors.tuna.tsinghua.edu.cn/docker-ce" /etc/apt/sources.list 2>/dev/null; then
        if ! [ -f /etc/apt/keyrings/docker.gpg ]; then
            info "为清华镜像源的Docker仓库添加GPG密钥..."
            run_cmd "curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg" "下载Docker官方GPG密钥"
            run_cmd "sudo chmod a+r /etc/apt/keyrings/docker.gpg" "设置密钥权限"
            docker_mirror_gpg_added=true
        fi
    fi
    
    # 检查阿里云镜像源的Docker仓库
    if grep -q "mirrors.aliyun.com/docker-ce" /etc/apt/sources.list.d/* 2>/dev/null || grep -q "mirrors.aliyun.com/docker-ce" /etc/apt/sources.list 2>/dev/null; then
        if ! [ -f /etc/apt/keyrings/docker.gpg ] && [ "$docker_mirror_gpg_added" = false ]; then
            info "为阿里云镜像源的Docker仓库添加GPG密钥..."
            run_cmd "curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg" "下载Docker官方GPG密钥"
            run_cmd "sudo chmod a+r /etc/apt/keyrings/docker.gpg" "设置密钥权限"
        fi
    fi
    
    success "GPG密钥检查完成"
}

# ===== 🔧 通用系统镜像源配置函数 =====
configure_system_mirror() {
    local mirror_url="$1"
    local mirror_name="$2"
    
    info "配置 $mirror_name 系统镜像源..."
    
    # 备份原配置
    run_cmd "sudo cp /etc/apt/sources.list /etc/apt/sources.list.bak.$(date +%Y%m%d%H%M%S)" "备份原 sources.list"
    
    # 检测系统版本
    local codename=$(lsb_release -cs)
    
    # 华为云镜像URL结构特殊处理
    if [ "$mirror_name" = "huawei" ]; then
        mirror_url="https://repo.huaweicloud.com/ubuntu"
    fi
    
    # 根据Ubuntu版本生成对应的源
    local sources_content
    case $codename in
        "focal")
            sources_content=$(cat <<EOF
deb ${mirror_url}/ubuntu/ focal main restricted universe multiverse
deb ${mirror_url}/ubuntu/ focal-updates main restricted universe multiverse
deb ${mirror_url}/ubuntu/ focal-backports main restricted universe multiverse
deb ${mirror_url}/ubuntu/ focal-security main restricted universe multiverse
EOF
)
            ;;
        "jammy")
            sources_content=$(cat <<EOF
deb ${mirror_url}/ubuntu/ jammy main restricted universe multiverse
deb ${mirror_url}/ubuntu/ jammy-updates main restricted universe multiverse
deb ${mirror_url}/ubuntu/ jammy-backports main restricted universe multiverse
deb ${mirror_url}/ubuntu/ jammy-security main restricted universe multiverse
EOF
)
            ;;
        "noble")
            sources_content=$(cat <<EOF
deb ${mirror_url}/ubuntu/ noble main restricted universe multiverse
deb ${mirror_url}/ubuntu/ noble-updates main restricted universe multiverse
deb ${mirror_url}/ubuntu/ noble-backports main restricted universe multiverse
deb ${mirror_url}/ubuntu/ noble-security main restricted universe multiverse
EOF
)
            ;;
        *)
            warning "未知的Ubuntu版本 $codename，使用通用替换方法"
            run_cmd "sudo sed -i 's|http://.*.ubuntu.com|${mirror_url}|g' /etc/apt/sources.list" "替换HTTP源为 $mirror_name"
            run_cmd "sudo sed -i 's|https://.*.ubuntu.com|${mirror_url}|g' /etc/apt/sources.list" "替换HTTPS源为 $mirror_name"
            ;;
    esac
    
    if [ -n "$sources_content" ]; then
        # 使用 tee 而不是 echo 避免转义问题
        echo "$sources_content" | sudo tee /etc/apt/sources.list > /dev/null
        log "✅ 成功: 写入 $mirror_name 源配置"
    fi
    
    # 检查是否设置了SKIP_APT_UPDATE环境变量
    if [ -n "$SKIP_APT_UPDATE" ] && [ "$SKIP_APT_UPDATE" = "true" ]; then
        info "跳过GPG密钥检查（用户确认已手动执行系统更新）"
    else
        # 添加缺失的GPG密钥
        add_missing_gpg_keys
    fi
    
    run_cmd "sudo apt update" "更新软件包列表"
    success "系统镜像源已切换为 $mirror_name"
}

# ===== 🐳 安装 Docker CE 与 Compose 插件 =====
install_docker() {
    info "安装 Docker CE 与 Compose 插件..."
    run_cmd "sudo install -m 0755 -d /etc/apt/keyrings" "创建密钥目录"
    
    # 检测当前使用的APT源，选择相应的Docker仓库
    info "检测当前APT源配置..."
    local docker_repo_url="https://download.docker.com/linux/ubuntu"
    local repo_name="Docker官方"
    
    # 检查是否使用清华源
    if grep -q "mirrors.tuna.tsinghua.edu.cn" /etc/apt/sources.list 2>/dev/null || \
       ( [ -d /etc/apt/sources.list.d ] && grep -r -q "mirrors.tuna.tsinghua.edu.cn" /etc/apt/sources.list.d/ 2>/dev/null ); then
        docker_repo_url="https://mirrors.tuna.tsinghua.edu.cn/docker-ce/linux/ubuntu"
        repo_name="清华镜像源"
        info "检测到清华镜像源，使用清华镜像源的Docker仓库"
    
    # 检查是否使用阿里云源
    elif grep -q "mirrors.aliyun.com" /etc/apt/sources.list 2>/dev/null || \
         ( [ -d /etc/apt/sources.list.d ] && grep -r -q "mirrors.aliyun.com" /etc/apt/sources.list.d/ 2>/dev/null ); then
        docker_repo_url="https://mirrors.aliyun.com/docker-ce/linux/ubuntu"
        repo_name="阿里云镜像源"
        info "检测到阿里云镜像源，使用阿里云镜像源的Docker仓库"
    
    # 检查是否使用华为云源
    elif grep -q "repo.huaweicloud.com" /etc/apt/sources.list 2>/dev/null || \
         ( [ -d /etc/apt/sources.list.d ] && grep -r -q "repo.huaweicloud.com" /etc/apt/sources.list.d/ 2>/dev/null ); then
        docker_repo_url="https://repo.huaweicloud.com/docker-ce/linux/ubuntu"
        repo_name="华为云镜像源"
        info "检测到华为云镜像源，使用华为云镜像源的Docker仓库"
    
    # 检查是否使用中科大源
    elif grep -q "mirrors.ustc.edu.cn" /etc/apt/sources.list 2>/dev/null || \
         ( [ -d /etc/apt/sources.list.d ] && grep -r -q "mirrors.ustc.edu.cn" /etc/apt/sources.list.d/ 2>/dev/null ); then
        docker_repo_url="https://mirrors.ustc.edu.cn/docker-ce/linux/ubuntu"
        repo_name="中科大镜像源"
        info "检测到中科大镜像源，使用中科大镜像源的Docker仓库"
    
    # 检查是否使用网易源
    elif grep -q "mirrors.163.com" /etc/apt/sources.list 2>/dev/null || \
         ( [ -d /etc/apt/sources.list.d ] && grep -r -q "mirrors.163.com" /etc/apt/sources.list.d/ 2>/dev/null ); then
        docker_repo_url="https://mirrors.163.com/docker-ce/linux/ubuntu"
        repo_name="网易镜像源"
        info "检测到网易镜像源，使用网易镜像源的Docker仓库"
    
    else
        info "使用Docker官方仓库"
    fi
    
    info "使用 $repo_name 的Docker仓库: $docker_repo_url"
    
    # 检查是否已经添加了相应的Docker仓库
    local has_docker_repo=false
    if [ -f /etc/apt/sources.list.d/docker.list ] && grep -q "$docker_repo_url" /etc/apt/sources.list.d/docker.list 2>/dev/null; then
        has_docker_repo=true
        info "$repo_name 的Docker仓库已配置"
    fi
    
    if [ "$has_docker_repo" = false ]; then
        run_cmd "echo \"deb [arch=\$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] $docker_repo_url \$(lsb_release -cs) stable\" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null" "添加$repo_name的Docker软件源"
    fi
    
    run_cmd "sudo apt update" "更新软件包列表"
    run_cmd "sudo apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin" "安装Docker及Compose插件"
    
    success "Docker CE 和 Compose 插件安装完成"
}


# ===== 🌐 Docker镜像加速器测试（修改dry-run显示） =====
test_docker_mirror_speed() {
    if [ "$DRY_RUN" = true ]; then
        # 在dry-run模式下返回一个模拟的镜像URL
        echo "https://registry.cn-hangzhou.aliyuncs.com"
        return 0
    fi
    
    # 使用子shell来隔离输出，只返回镜像URL
    (
        info "开始测试国内常用Docker镜像源速度..."
        
        declare -A docker_mirrors=(
            ["阿里云"]="https://registry.cn-hangzhou.aliyuncs.com"
            ["腾讯云"]="https://mirror.ccs.tencentyun.com"
            ["华为云"]="https://05cec34aabf534f1a85d6febc80a2750d3f4b9c9c5ac3aa5.mirror.swr.myhuaweicloud.com"
            ["网易"]="https://hub-mirror.c.163.com"
            ["中科大"]="https://docker.mirrors.ustc.edu.cn"
        )
        
        local fastest_mirror=""
        local fastest_name=""
        local min_time=999.0
        
        for mirror_name in "${!docker_mirrors[@]}"; do
            local mirror_url="${docker_mirrors[$mirror_name]}"
            info "测试 $mirror_name 镜像源..."
            
            local total_time=0
            local valid_tests=0
            local test_results=()
            
            for i in {1..3}; do
                local time_ms
                # 使用更严格的超时和错误处理
                time_ms=$(curl -o /dev/null -s -w "%{time_total}\n" --connect-timeout 3 --max-time 5 \
                         "$mirror_url" 2>/dev/null || echo "999.0")
                
                # 验证时间格式和范围
                if [[ $time_ms =~ ^[0-9]+\.?[0-9]*$ ]] && (( $(echo "$time_ms < 5" | bc -l) )); then
                    total_time=$(echo "$total_time + $time_ms" | bc -l)
                    ((valid_tests++))
                    test_results+=("$time_ms")
                    echo "  第${i}次: ${time_ms}s"
                else
                    warning "  第${i}次测试失败"
                    test_results+=("失败")
                fi
                sleep 1
            done
            
            if [ $valid_tests -gt 0 ]; then
                local avg_time=$(echo "scale=3; $total_time / $valid_tests" | bc -l)
                # 确保平均时间格式正确
                if [[ $avg_time == \.* ]]; then
                    avg_time="0$avg_time"
                fi
                echo "  $mirror_name 平均响应时间: ${avg_time}s"
                
                if (( $(echo "$avg_time < $min_time" | bc -l) )); then
                    min_time=$avg_time
                    fastest_mirror="$mirror_url"
                    fastest_name="$mirror_name"
                fi
            else
                warning "$mirror_name 所有测试均失败"
            fi
            echo
        done
        
        if [ -n "$fastest_mirror" ]; then
            success "选择最快的Docker镜像源: $fastest_name (响应时间: ${min_time}s)"
            # 只输出镜像URL，不输出任何其他内容
            echo "$fastest_mirror"
        else
            error "所有Docker镜像源测试均失败，使用默认阿里云镜像源"
            echo "https://registry.cn-hangzhou.aliyuncs.com"
        fi
    )
}

# ===== ⚙️ 配置Docker镜像加速器（完全重写） =====
config_daemon() {
    info "测试并配置最快的 Docker 镜像加速器..."
    
    if [ "$DRY_RUN" = true ]; then
        echo "  - 测试各Docker镜像源速度"
        echo "  - 选择最快的镜像源"
        echo "  - 生成 /etc/docker/daemon.json 配置文件"
        echo ""
        echo "📋 将要生成的 daemon.json 内容："
        cat <<EOF
{
  "registry-mirrors": ["https://registry.cn-hangzhou.aliyuncs.com"],
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "100m",
    "max-file": "3"
  }
}
EOF
        echo ""
        return 0
    fi
    
    # 获取最快的镜像URL（只获取URL，不包含任何日志输出）
    local fastest_mirror=$(test_docker_mirror_speed | tail -1)
    
    # 验证获取的镜像URL
    if [[ -z "$fastest_mirror" || ! "$fastest_mirror" =~ ^https?:// ]]; then
        error "获取镜像URL失败，使用默认阿里云镜像源"
        fastest_mirror="https://registry.cn-hangzhou.aliyuncs.com"
    fi
    
    info "使用镜像加速器: $fastest_mirror"
    
    run_cmd "sudo mkdir -p /etc/docker" "创建Docker配置目录"
    
    # 检查是否已存在配置
    if [ -f /etc/docker/daemon.json ] && [ -s /etc/docker/daemon.json ]; then
        info "检测到已存在的 daemon.json 配置，将在其基础上添加镜像加速器"
        run_cmd "sudo cp /etc/docker/daemon.json /etc/docker/daemon.json.bak.$(date +%Y%m%d%H%M%S)" "备份原Docker配置"
    fi
    
    # 创建新的配置 - 使用绝对安全的方式
    info "写入 Docker 配置文件..."
    cat <<EOF | sudo tee /etc/docker/daemon.json > /dev/null
{
  "registry-mirrors": ["$fastest_mirror"],
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "100m",
    "max-file": "3"
  }
}
EOF
    
    # 验证配置文件
    if validate_json_config "/etc/docker/daemon.json"; then
        log "✅ 成功: 配置Docker镜像加速器"
    else
        error "Docker 配置文件格式错误，恢复备份"
        restore_docker_config
        return 1
    fi
    
    run_cmd "sudo systemctl daemon-reload" "重新加载systemd配置"
    run_cmd "sudo systemctl restart docker" "重启Docker服务"
    
    # 验证 Docker 服务状态
    if check_docker_status; then
        success "Docker 镜像加速器配置完成"
        info "当前镜像加速器配置:"
        sudo docker info 2>/dev/null | grep -A 5 "Registry Mirrors" || echo "    无法获取镜像加速器信息，请稍后重试"
    else
        error "Docker 启动失败，恢复原配置"
        restore_docker_config
        return 1
    fi
}

# ===== ✅ 验证JSON配置 =====
validate_json_config() {
    local config_file="$1"
    
    if [ ! -f "$config_file" ]; then
        error "配置文件不存在: $config_file"
        return 1
    fi
    
    # 检查文件是否包含颜色代码
    if grep -q $'\x1b\[' "$config_file"; then
        error "配置文件中检测到ANSI颜色代码"
        return 1
    fi
    
    # 检查文件是否包含日志信息
    if grep -q -E "\[INFO\]|\[SUCCESS\]|\[ERROR\]|\[WARNING\]" "$config_file"; then
        error "配置文件中检测到日志信息"
        return 1
    fi
    
    # 验证JSON格式
    if command -v python3 >/dev/null 2>&1; then
        if python3 -m json.tool "$config_file" > /dev/null 2>&1; then
            return 0
        else
            error "JSON 格式验证失败"
            return 1
        fi
    else
        warning "跳过 JSON 格式验证 (python3 未安装)"
        return 0
    fi
}

# ===== 🔄 恢复Docker配置 =====
restore_docker_config() {
    info "尝试恢复 Docker 配置..."
    local backup_file=$(ls -t /etc/docker/daemon.json.bak.* 2>/dev/null | head -1)
    
    if [ -n "$backup_file" ]; then
        run_cmd "sudo cp '$backup_file' /etc/docker/daemon.json" "恢复备份配置"
    else
        run_cmd "sudo rm -f /etc/docker/daemon.json" "删除损坏的配置"
    fi
    
    run_cmd "sudo systemctl daemon-reload" "重新加载systemd配置"
    run_cmd "sudo systemctl restart docker" "重启Docker服务"
}

# ===== 🔍 检查Docker状态 =====
check_docker_status() {
    if systemctl is-active --quiet docker; then
        if timeout 10s sudo docker info >/dev/null 2>&1; then
            return 0
        else
            return 1
        fi
    else
        return 1
    fi
}

# ===== 👤 加入docker用户组 =====
post_install() {
    info "将当前用户加入 docker 组..."
    run_cmd "sudo usermod -aG docker \$USER" "添加用户到docker组"
    
    success "用户已加入 docker 组，请执行以下命令之一："
    echo "  1. 重新登录系统"
    echo "  2. 执行: newgrp docker" 
    echo "  3. 重启系统"
    echo
    warning "注意：需要重新登录后 docker 权限才能生效"
    
    if [ "$DRY_RUN" = false ]; then
        echo
        info "当前版本信息："
        docker --version 2>/dev/null || echo "    Docker 未安装或未在PATH中"
        docker compose version 2>/dev/null || echo "    Docker Compose 未安装"
    fi
    
    success "Docker 安装与配置完成！"
}

# ===== 📋 菜单选择 =====
show_menu() {
    check_system

    while true; do
        echo -e "\n请选择要执行的操作（输入数字）："
        echo -e "0) 退出"
        echo -e "1) 准备环境"
        echo -e "2) 切换系统镜像源（多选）"
        echo -e "3) 安装 Docker CE 与 Compose"
        echo -e "4) 测试并配置最快的 Docker 镜像加速器"
        echo -e "5) 加入 docker 用户组并验证"
        echo -e "6) 全部执行（推荐）"
        echo -ne "请输入选项编号： "
        read -r choice

        case "$choice" in
            0) echo -e "已退出菜单。"; break ;;
            1) prepare_env ;;
            2) setup_system_mirror ;;
            3) install_docker ;;
            4) config_daemon ;;
            5) post_install ;;
            6) 
                prepare_env 
                setup_system_mirror
                install_docker
                config_daemon
                post_install
                ;;
            *) echo -e "无效选项，请重新输入。" ;;
        esac
    done
}


# ===== 🚀 自动安装模式 =====
auto_install() {
    info "开始自动安装 Docker..."
    check_system
    
    # 在自动模式下，先检查系统状态
    info "检查系统状态..."
    
    # 检查网络连接
    if ! ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1; then
        warning "网络连接可能有问题，无法ping通 8.8.8.8"
        warning "在自动模式下，如果apt-get update失败，脚本将继续尝试安装Docker"
    fi
    
    # 检查磁盘空间
    local disk_usage
    disk_usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//' 2>/dev/null || echo "0")
    if [ "$disk_usage" -gt 90 ]; then
        warning "磁盘空间不足: 使用率 ${disk_usage}%"
    fi
    
    # 显示自动模式下的注意事项
    echo ""
    echo "⚠️  自动安装模式注意事项："
    echo "  1. 脚本将尝试自动执行所有步骤"
    echo "  2. 如果遇到网络问题，apt-get update可能会失败"
    echo "  3. 如果apt-get update失败，脚本将继续尝试安装Docker"
    echo "  4. 如果安装失败，请检查日志文件: $LOG_FILE"
    echo ""
    
    # 等待3秒，让用户看到提示
    sleep 3
    
    prepare_env
    setup_fastest_system_mirror
    install_docker
    config_daemon
    post_install
    
    echo
    success "🎉 Docker 自动安装完成！"
    echo "📝 请重新登录系统或执行 'newgrp docker' 使权限生效"
    echo "🔧 验证安装: docker --version && docker compose version"
    echo "🐳 测试运行: docker run hello-world"
}

# ===== 🎯 参数解析 =====
parse_arguments() {
    for arg in "$@"; do
        case $arg in
            --auto)
                AUTO_MODE=true
                ;;
            --dry-run)
                DRY_RUN=true
                ;;
            --log-file=*)
                LOG_FILE="${arg#*=}"
                ;;
            *)
                error "未知参数: $arg"
                echo "用法: $0 [--auto] [--dry-run] [--log-file=/path/to/log]"
                exit 1
                ;;
        esac
    done
}

# ===== 🎪 干跑模式展示（更新显示内容） =====
show_dry_run() {
    echo "[DRY-RUN] 将执行以下操作："
    echo "  - check_system (系统检查)"
    echo "  - prepare_env (环境准备)"
    echo "  - setup_fastest_system_mirror (自动选择最快系统镜像源)"
    echo "  - install_docker (安装Docker CE与Compose插件)"
    echo "  - config_daemon (测试并配置最快的Docker镜像加速器)"
    echo "  - post_install (用户组配置)"
    echo ""
    echo "📋 示例配置文件 /etc/docker/daemon.json："
    cat <<EOF
{
  "registry-mirrors": ["https://registry.cn-hangzhou.aliyuncs.com"],
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "100m",
    "max-file": "3"
  }
}
EOF
    echo ""
    echo "[DRY-RUN] 日志将写入: $LOG_FILE"
    echo "[DRY-RUN] 实际系统不会被修改"
}

# ===== 🚀 主程序入口 =====
main() {
    # 解析命令行参数
    parse_arguments "$@"
    
    # 创建日志文件
    sudo touch "$LOG_FILE" 2>/dev/null || {
        LOG_FILE="/tmp/docker-setup.log"
        touch "$LOG_FILE"
    }
    sudo chmod 644 "$LOG_FILE" 2>/dev/null || true
    
    echo -e "\033[1;36m"
    echo "=========================================="
    echo "   Docker 自动安装脚本"
    echo "   支持 Ubuntu 20.04/22.04/24.04"
    echo "   自动选择最快国内镜像源"
    echo "=========================================="
    echo -e "\033[0m"
    
    log "脚本开始执行"
    log "参数: AUTO_MODE=$AUTO_MODE, DRY_RUN=$DRY_RUN, LOG_FILE=$LOG_FILE"
    
    # 干跑模式处理
    if [ "$DRY_RUN" = true ]; then
        show_dry_run
        log "Dry-run 模式执行完成"
        exit 0
    fi
    
    # 在所有模式下，都要求用户确认已经手动执行了系统更新
    echo ""
    echo "==========================================="
    echo "   Docker 自动安装脚本"
    echo "   支持 Ubuntu 20.04/22.04/24.04"
    echo "   自动选择最快国内镜像源"
    echo "==========================================="
    echo ""
    echo "[重要提示] 在继续之前，请确保您已经手动执行了系统更新："
    echo "sudo apt update && sudo apt upgrade -y"
    echo ""
    
    # 检查是否在自动模式下
    if [ "$AUTO_MODE" = true ]; then
        echo "🔧 自动模式已启用，但强烈建议先手动执行系统更新"
        echo "   您可以在新终端中执行: sudo apt update && sudo apt upgrade -y"
        echo "   然后按回车键继续，或按 Ctrl+C 退出脚本手动执行"
        echo ""
        read -p "是否已完成系统更新？(y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            echo "请先完成系统更新后再运行此脚本。"
            exit 1
        fi
    else
        read -p "是否已完成系统更新？(y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            echo "请先完成系统更新后再运行此脚本。"
            exit 1
        fi
    fi
    
    # 如果用户确认已完成系统更新，设置环境变量告诉prepare_env跳过apt-get update
    export SKIP_APT_UPDATE=true
    info "假设系统已更新，跳过 apt-get update 步骤"
    
    # 自动模式处理
    if [ "$AUTO_MODE" = true ]; then
        auto_install
        log "自动模式执行完成"
        exit 0
    fi
    
    # 交互式菜单模式
    show_menu
    log "交互式模式执行完成"
}

# 执行主函数
main "$@"
