# Docker 自动安装脚本使用说明

## 🎯 功能特性

### ✅ 自动优化
- **智能测速**：自动测试并选择最快的国内镜像源
- **系统兼容**：支持 Ubuntu 20.04/22.04/24.04
- **完整套件**：安装 Docker CE + Containerd + Docker Compose 插件

### ✅ 镜像加速
- **系统源加速**：清华源、阿里云、华为云、中科大、网易
- **Docker加速**：自动选择最快Docker镜像加速器
- **双重加速**：系统软件包 + 容器镜像全面加速

### ✅ 安全可靠
- **操作预览**：dry-run 模式预览执行流程
- **配置备份**：自动备份原有配置文件
- **完整日志**：详细的操作日志记录

## 🚀 快速开始

### 一键安装（推荐）
```bash
# 自动模式安装（最快最简单）
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto
```

## 📋 安装方式

### 1. 自动安装模式（CI/CD友好）
```bash
# 完全自动安装，无需交互
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto

# 自动安装并指定日志文件
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/tmp/docker-install.log
```

### 2. 干跑测试模式（安全预览）
```bash
# 预览将要执行的操作，不实际修改系统
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --dry-run

# 组合使用：预览自动安装流程
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --dry-run
```

### 3. 交互式菜单模式（推荐新手）
```bash
# 显示交互菜单，分步选择安装选项
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh)
```

**注意**：安装完成后请重新登录系统或执行 `newgrp docker` 使docker组权限生效。

## 🛠️ 安装流程

### 自动安装流程
1. **系统检查** - 验证Ubuntu版本和依赖
2. **环境准备** - 更新系统并安装基础工具
3. **系统镜像源** - 自动选择最快Ubuntu镜像源
4. **Docker安装** - 安装Docker CE和Compose插件
5. **镜像加速** - 配置最快Docker镜像加速器
6. **权限配置** - 将用户加入docker组

### 手动选择流程
通过交互菜单可选择：
- 准备环境
- 切换系统镜像源（多选）
- 安装 Docker CE 与 Compose
- 测试并配置Docker镜像加速器
- 加入 docker 用户组
- 全部执行（推荐）

## ⚙️ 命令行参数列表

| 参数 | 简写 | 说明 | 示例 |
|------|------|------|------|
| `--auto` | 无 | 自动模式，跳过所有交互 | `--auto` |
| `--dry-run` | 无 | 干跑模式，仅预览不执行 | `--dry-run` |
| `--log-file=PATH` | 无 | 指定自定义日志文件路径 | `--log-file=/tmp/my.log` |
| 无参数 | 无 | 交互式菜单模式（默认） | 无 |

### 🎯 参数详细说明

#### `--auto` - 自动模式
**功能**：完全自动安装，无需任何用户交互
**使用场景**：CI/CD、批量部署、无人值守安装
**执行流程**：
1. 系统环境检查
2. 安装基础依赖
3. 自动选择最快系统镜像源
4. 安装Docker CE + Compose插件
5. 配置最快Docker镜像加速器
6. 配置用户权限

**示例**：
```bash
# 基本自动安装
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto

# 自动安装并指定日志
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/var/log/docker-auto-install.log
```

#### `--dry-run` - 干跑模式
**功能**：预览执行流程，不实际修改系统
**使用场景**：测试、审计、安全检查
**输出内容**：
- 将要执行的函数列表
- 关键命令预览
- 日志文件位置
- 系统修改预览

**示例**：
```bash
# 预览安装流程
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --dry-run

# 预览自动安装流程
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --dry-run
```

#### `--log-file=PATH` - 日志文件
**功能**：指定自定义日志文件路径
**默认值**：`/var/log/docker-setup.log`
**权限要求**：需要写入权限的目标路径
**使用场景**：自定义日志存储、权限受限环境

**示例**：
```bash
# 使用默认日志位置
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto

# 指定自定义日志文件
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/home/user/docker-install.log

# 临时目录日志（无sudo权限时）
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/tmp/docker-setup.log
```

#### 无参数 - 交互模式
**功能**：显示交互式菜单，用户可选择具体操作
**菜单选项**：
1. 准备环境
2. 切换系统镜像源（多选）
3. 安装 Docker CE 与 Compose
4. 测试并配置最快的Docker镜像加速器
5. 加入 docker 用户组并验证
6. 全部执行（推荐）
7. 退出

**示例**：
```bash
# 交互式安装
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh)
```

### 🔄 参数组合使用

#### 有效组合
```bash
# 自动安装 + 干跑测试
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --dry-run

# 自动安装 + 自定义日志
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/custom/path.log

# 干跑测试 + 自定义日志
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --dry-run --log-file=/tmp/preview.log
```

#### 无效组合
```bash
# 错误：多余的参数（脚本会报错）
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --invalid-param

# 错误：未知参数
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) -a
```

### 🛠️ 使用场景示例

#### 场景1：生产环境部署
```bash
# 全自动安装，日志记录到系统目录
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/var/log/docker-production-install.log
```

#### 场景2：测试环境验证
```bash
# 先预览，再安装
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --dry-run
# 确认无误后执行实际安装
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto
```

#### 场景3：受限权限环境
```bash
# 使用用户目录存储日志
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=~/docker-setup.log
```

#### 场景4：批量服务器部署
```bash
# 在多台服务器上执行
servers="web1 web2 db1 db2"
for server in $servers; do
  echo "在 $server 上安装 Docker..."
  ssh $server "bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/tmp/docker-$server.log"
done
```

#### 场景5：故障排查
```bash
# 详细日志记录，便于排查问题
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/var/log/docker-debug-$(date +%Y%m%d-%H%M%S).log
```

### 📊 参数优先级

当多个参数同时使用时，执行顺序如下：

1. **参数解析** → 2. **日志初始化** → 3. **干跑检查** → 4. **自动模式检查** → 5. **交互模式**

#### 执行流程图
```
开始
  ↓
解析参数 (--auto, --dry-run, --log-file)
  ↓
初始化日志系统
  ↓
检查 --dry-run ? → 是 → 显示预览并退出
  ↓ 否
检查 --auto ? → 是 → 执行自动安装
  ↓ 否
显示交互菜单
  ↓
结束
```

### 🐛 错误处理

#### 参数错误
```bash
# 未知参数会显示错误信息和使用方法
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --invalid

# 输出：
# [ERROR] 未知参数: --invalid
# 用法: docker-install.sh [--auto] [--dry-run] [--log-file=/path/to/log]
```

#### 权限错误
```bash
# 如果日志文件无法创建，会自动回退到临时目录
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/root/docker.log

# 输出警告并使用 /tmp/docker-setup.log 作为备用
```

### 💡 最佳实践建议

1. **生产环境**：始终使用 `--auto --log-file` 组合
2. **测试环境**：先 `--dry-run` 验证，再实际执行
3. **故障排查**：保留日志文件便于分析
4. **批量部署**：结合SSH在多个服务器执行

这些参数设计确保了脚本在各种场景下的灵活性和可靠性。

## 🔧 安装后验证

### 检查安装结果
```bash
# 检查版本
docker --version
docker compose version

# 测试Docker运行
docker run hello-world

# 检查镜像加速器
docker info | grep -A 5 "Registry Mirrors"
```

### 权限生效
安装完成后需要**重新登录**或执行：
```bash
newgrp docker
```

## 📊 支持的镜像源

### 系统镜像源
- 🏫 **清华源** (tuna) - 教育网优选
- ☁️ **阿里云** - 全国覆盖良好  
- ☁️ **华为云** - 华南地区优化
- 🎓 **中科大** - 教育网优势
- 🐟 **网易** - 稳定备用

### Docker镜像加速器
- 阿里云容器镜像服务
- 腾讯云镜像加速
- 华为云SWR镜像
- 网易镜像中心
- 中科大镜像站

## 🐛 故障排除

### 常见问题
```bash
# 1. 权限问题
sudo usermod -aG docker $USER
newgrp docker

# 2. 服务状态检查
sudo systemctl status docker
sudo systemctl restart docker

# 3. 查看安装日志
tail -f /var/log/docker-setup.log

# 4. 手动测试镜像源
curl -I https://download.docker.com
```

### 网络问题
如果直接下载失败：
```bash
# 先下载脚本再执行
curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh -o docker-install.sh
chmod +x docker-install.sh
./docker-install.sh --auto
```

## 📝 日志文件

脚本执行日志默认位置：
```bash
/var/log/docker-setup.log
```

查看日志：
```bash
# 实时查看
tail -f /var/log/docker-setup.log

# 查看最近记录
tail -100 /var/log/docker-setup.log

# 搜索错误信息
grep -i error /var/log/docker-setup.log
```

## 🔄 卸载 Docker

如需卸载Docker：
```bash
sudo apt purge docker-ce docker-ce-cli containerd.io docker-compose-plugin
sudo rm -rf /var/lib/docker
sudo rm -rf /var/lib/containerd
```

## 💡 使用建议

### 生产环境
```bash
# 使用自动模式并记录详细日志
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --log-file=/var/log/docker-install-$(date +%Y%m%d).log
```

### 测试环境
```bash
# 先干跑测试，再实际安装
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto --dry-run
bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto
```

### 批量部署
```bash
# 在多个服务器上执行
for server in server1 server2 server3; do
  ssh $server 'bash <(curl -sSL https://gitlab.com/imno0001/docker-installation/-/raw/master/docker.sh/docker.sh) --auto'
done
```

**注意**：安装完成后请重新登录系统或执行 `newgrp docker` 使docker组权限生效。
