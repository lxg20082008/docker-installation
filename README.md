# Docker 自动安装脚本使用说明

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

## ⚙️ 命令行参数

| 参数 | 说明 | 示例 |
|------|------|------|
| `--auto` | 自动模式，跳过交互 | `--auto` |
| `--dry-run` | 干跑模式，仅预览 | `--dry-run` |
| `--log-file=PATH` | 指定日志文件路径 | `--log-file=/tmp/install.log` |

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

---

**注意**：安装完成后请重新登录系统或执行 `newgrp docker` 使docker组权限生效。

----
