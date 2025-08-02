#!/bin/bash

# CRM系统本地Docker启动脚本
# 支持门面模式的统一管理界面

set -e

# 颜色输出函数
print_info() {
    echo -e "\033[32m[INFO]\033[0m $1"
}

print_error() {
    echo -e "\033[31m[ERROR]\033[0m $1"
}

print_warning() {
    echo -e "\033[33m[WARNING]\033[0m $1"
}

# 检查网络连接
check_network() {
    print_info "检查网络连接..."
    
    # 检查Docker守护进程
    if ! docker info >/dev/null 2>&1; then
        print_error "Docker守护进程未运行"
        exit 1
    fi
    
    # 检查基本网络连接
    if ! ping -c 1 -W 5 8.8.8.8 >/dev/null 2>&1; then
        print_warning "网络连接可能有问题，但继续执行..."
    fi
    
    print_info "网络检查完成"
}

# 检查必要的工具
check_requirements() {
    print_info "检查环境依赖..."
    
    if ! command -v docker >/dev/null 2>&1; then
        print_error "Docker未安装或不在PATH中"
        exit 1
    fi
    
    if ! docker compose version >/dev/null 2>&1; then
        print_error "Docker Compose V2未安装或不可用"
        exit 1
    fi
    
    if ! command -v curl >/dev/null 2>&1; then
        print_warning "curl未安装，健康检查可能不工作"
    fi
    
    check_network
    print_info "环境检查通过"
}

# 构建JAR包
build_jar() {
    print_info "构建CRM后端JAR包..."
    
    cd yshop-crm
    
    # 检查是否有maven wrapper
    if [ -f "./mvnw" ]; then
        ./mvnw clean package -DskipTests
    elif command -v mvn >/dev/null 2>&1; then
        mvn clean package -DskipTests
    else
        print_error "未找到Maven，请安装Maven或使用Maven Wrapper"
        exit 1
    fi
    
    cd ..
    print_info "JAR包构建完成"
}

# 构建前端应用
build_frontend() {
    print_info "构建CRM前端应用..."
    
    # 检查Dockerfile是否存在
    if [ ! -f "yshop-crm-vue/Dockerfile" ]; then
        print_error "未找到前端Dockerfile: yshop-crm-vue/Dockerfile"
        exit 1
    fi
    
    # 使用docker compose构建前端镜像
    print_info "构建前端Docker镜像..."
    if ! docker compose -f docker-compose.crm-local.yml build crm-frontend; then
        print_error "前端Docker镜像构建失败"
        exit 1
    fi
    
    print_info "前端构建完成"
}

# 导入数据库
import_database() {
    print_info "导入CRM数据库..."
    
    # 等待MySQL启动
    print_info "等待MySQL启动..."
    sleep 30
    
    # 导入CRM数据
    docker compose -f docker-compose.crm-local.yml exec mysql \
        mysql -uroot -pmysql_pass_w0rd yshop_crm < /docker-entrypoint-initdb.d/yshop-crm.sql || {
        print_warning "数据库可能已存在，继续执行..."
    }
    
    print_info "数据库导入完成"
}

# 等待服务健康
wait_for_service_health() {
    local service_name=$1
    local max_attempts=${2:-30}
    local attempt=1
    
    print_info "等待 $service_name 服务健康检查..."
    
    while [ $attempt -le $max_attempts ]; do
        if docker compose -f docker-compose.crm-local.yml ps $service_name | grep -q "healthy\|Up"; then
            print_info "$service_name 服务已就绪"
            return 0
        fi
        
        print_info "等待 $service_name 服务启动... ($attempt/$max_attempts)"
        sleep 10
        attempt=$((attempt + 1))
    done
    
    print_error "$service_name 服务健康检查超时"
    return 1
}

# 启动服务
start_services() {
    print_info "启动CRM服务..."
    
    # 停止可能存在的旧容器
    print_info "清理旧容器..."
    docker compose -f docker-compose.crm-local.yml down --remove-orphans || true
    
    # 清理悬空镜像
    docker image prune -f >/dev/null 2>&1 || true
    
    # 启动基础服务（MySQL和Redis）
    print_info "启动基础服务（MySQL、Redis）..."
    docker compose -f docker-compose.crm-local.yml up -d mysql redis
    
    # 等待基础服务就绪
    if ! wait_for_service_health mysql 20; then
        print_error "MySQL启动失败"
        docker compose -f docker-compose.crm-local.yml logs mysql
        exit 1
    fi
    
    if ! wait_for_service_health redis 10; then
        print_error "Redis启动失败"
        docker compose -f docker-compose.crm-local.yml logs redis
        exit 1
    fi
    
    # 启动应用服务
    print_info "启动应用服务..."
    if ! docker compose -f docker-compose.crm-local.yml up -d crm-backend; then
        print_error "后端服务启动失败"
        docker compose -f docker-compose.crm-local.yml logs crm-backend
        exit 1
    fi
    
    # 等待后端服务就绪
    if ! wait_for_service_health crm-backend 30; then
        print_error "后端服务启动失败"
        docker compose -f docker-compose.crm-local.yml logs crm-backend
        exit 1
    fi
    
    # 启动前端服务
    print_info "启动前端服务..."
    if ! docker compose -f docker-compose.crm-local.yml up -d crm-frontend; then
        print_error "前端服务启动失败"
        docker compose -f docker-compose.crm-local.yml logs crm-frontend
        exit 1
    fi
    
    # 等待前端服务就绪
    if ! wait_for_service_health crm-frontend 15; then
        print_error "前端服务启动失败"
        docker compose -f docker-compose.crm-local.yml logs crm-frontend
        exit 1
    fi
    
    # 验证服务状态
    print_info "验证服务状态..."
    if docker compose -f docker-compose.crm-local.yml ps | grep -q "Up"; then
        print_info "CRM服务启动成功！"
        print_info "================================"
        print_info "访问地址："
        print_info "前端系统: http://localhost:8081"
        print_info "后端API:  http://localhost:48081"
        print_info "数据库监控: http://localhost:48081/druid"
        print_info "健康检查: http://localhost:48081/actuator/health"
        print_info "================================"
        print_info "默认账号: admin / admin123"
        print_info ""
        print_info "如果无法访问，请等待1-2分钟再试，或运行: $0 status"
    else
        print_error "服务启动失败，请查看日志"
        docker compose -f docker-compose.crm-local.yml logs --tail=50
        exit 1
    fi
}

# 停止服务
stop_services() {
    print_info "停止CRM服务..."
    docker compose -f docker-compose.crm-local.yml down
    print_info "服务已停止"
}

# 查看服务状态
show_status() {
    print_info "CRM服务状态："
    docker compose -f docker-compose.crm-local.yml ps
    
    print_info "服务日志："
    docker compose -f docker-compose.crm-local.yml logs --tail=20
}

# 重启服务
restart_services() {
    print_info "重启CRM服务..."
    stop_services
    start_services
}

# 查看日志
show_logs() {
    docker compose -f docker-compose.crm-local.yml logs -f
}

# 网络诊断
diagnose_network() {
    print_info "CRM系统网络诊断..."
    
    print_info "1. Docker信息:"
    docker info | grep -E "(Server Version|Network|OS/Arch)" || true
    
    print_info "2. Docker网络列表:"
    docker network ls
    
    print_info "3. 容器状态:"
    docker compose -f docker-compose.crm-local.yml ps
    
    print_info "4. 网络连接测试:"
    ping -c 3 127.0.0.1 || true
    
    print_info "5. 端口占用检查:"
    if command -v ss >/dev/null 2>&1; then
        ss -tuln | grep -E ":8081|:48081|:3306|:6379" || true
    elif command -v netstat >/dev/null 2>&1; then
        netstat -tuln | grep -E ":8081|:48081|:3306|:6379" || true
    else
        print_warning "ss或netstat命令未找到，跳过端口检查"
    fi
    
    print_info "6. DNS解析测试:"
    nslookup google.com || true
    
    if command -v curl >/dev/null 2>&1; then
        print_info "7. 服务健康检查:"
        curl -s http://localhost:48081/actuator/health || print_warning "后端服务不可达"
        curl -s http://localhost:8081 >/dev/null || print_warning "前端服务不可达"
    fi
    
    print_info "网络诊断完成"
}

# 清理数据
clean_data() {
    print_warning "这将删除所有CRM数据，包括数据库和文件！"
    read -p "确认删除？(y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "清理数据..."
        docker compose -f docker-compose.crm-local.yml down -v --remove-orphans
        docker volume prune -f
        docker network prune -f
        docker image prune -f
        print_info "数据清理完成"
    else
        print_info "操作已取消"
    fi
}

# 显示帮助信息
show_help() {
    echo "CRM系统本地Docker管理脚本"
    echo ""
    echo "用法: $0 [命令]"
    echo ""
    echo "命令:"
    echo "  start     构建并启动CRM服务"
    echo "  stop      停止CRM服务"
    echo "  restart   重启CRM服务"
    echo "  status    查看服务状态"
    echo "  logs      查看服务日志"
    echo "  diagnose  网络和服务诊断"
    echo "  clean     清理所有数据"
    echo "  help      显示帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 start      # 启动服务"
    echo "  $0 status     # 查看状态"
    echo "  $0 diagnose   # 网络诊断"
    echo "  $0 logs       # 查看日志"
}

# 主程序
main() {
    case "${1:-help}" in
        "start")
            check_requirements
            build_jar
            build_frontend
            start_services
            ;;
        "stop")
            stop_services
            ;;
        "restart")
            restart_services
            ;;
        "status")
            show_status
            ;;
        "logs")
            show_logs
            ;;
        "diagnose"|"diag")
            diagnose_network
            ;;
        "clean")
            clean_data
            ;;
        "help"|"-h"|"--help")
            show_help
            ;;
        *)
            print_error "未知命令: $1"
            show_help
            exit 1
            ;;
    esac
}

# 执行主程序
main "$@" 