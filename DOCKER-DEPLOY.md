# CRM系统Docker部署指南

## 项目概述

本项目基于现有的多服务Docker部署架构，采用**门面模式**统一管理入口，**策略模式**支持不同部署环境，将yshop-crm客户关系管理系统无缝集成到现有的基础设施中。

### 技术架构

- **后端**: Spring Boot 3.2.2 + Java 17
- **前端**: Vue 3 + Vite + TypeScript  
- **数据库**: MySQL 5.7 (共享)
- **缓存**: Redis 6 (共享)
- **容器**: Docker + Docker Compose
- **代理**: Nginx (支持HTTPS)

## 快速开始

### 1. 环境要求

```bash
# 基础环境
- Docker 20.10+
- Docker Compose V2
- Maven 3.8+ (用于构建JAR包)
- Node.js 18+ & pnpm (如需本地开发)

# 系统要求  
- 内存: 4GB+
- 磁盘: 10GB+
```

### 2. 本地快速启动 (推荐)

```bash
# 克隆项目后，直接使用脚本启动
./start-crm-local.sh start

# 查看服务状态
./start-crm-local.sh status

# 查看实时日志
./start-crm-local.sh logs
```

### 3. 手动启动步骤

```bash
# 1. 构建后端JAR包
cd yshop-crm
mvn clean package -DskipTests
cd ..

# 2. 启动CRM服务 (仅CRM，不包含OA/ERP)
docker compose -f docker-compose.crm-local.yml up -d

# 3. 查看服务状态
docker compose -f docker-compose.crm-local.yml ps

# 4. 导入数据库 (首次启动需要)
# 等待MySQL启动后，手动导入yshop-crm/sql/yshop-crm.sql
```

### 4. 完整多服务启动

```bash
# 启动包含OA、ERP、CRM的完整系统
docker compose -f docker-compose.local.yml up -d
```

## 访问地址

### 本地环境 (CRM独立部署)

| 服务 | 地址 | 说明 |
|------|------|------|
| CRM前端 | http://localhost:8081 | 管理界面 |
| CRM后端API | http://localhost:48081 | RESTful API |
| 数据库监控 | http://localhost:48081/druid | Druid监控 |
| 健康检查 | http://localhost:48081/actuator/health | Spring Boot监控 |
| MySQL | localhost:3306 | 数据库连接 |
| Redis | localhost:6379 | 缓存连接 |

### 生产环境 (多服务集成)

| 服务 | 地址 | 说明 |
|------|------|------|
| CRM系统 | https://crm.llszone.com | HTTPS访问 |
| OA系统 | https://oa.llszone.com | 现有OA系统 |
| ERP系统 | https://erp.llszone.com | 现有ERP系统 |

## 配置说明

### 数据库配置

```yaml
# Docker环境自动配置
数据库: yshop_crm
用户: crm_user  
密码: CRM_Prod_Pass_2025
主机: mysql (容器网络内)
```

### Redis配置

```yaml
# Docker环境自动配置
主机: redis
端口: 6379
密码: Redis_Prod_Pass_2025
数据库: 1 (避免与OA/ERP冲突)
```

### 环境变量

```bash
# 后端环境变量
SPRING_PROFILES_ACTIVE=docker  # 使用Docker配置
TZ=Asia/Shanghai               # 时区设置
JAVA_OPTS=-Xms512m -Xmx1024m   # JVM参数

# 前端环境变量  
VITE_BASE_URL=http://localhost:48081    # API基础地址
VITE_API_URL=/admin-api                 # API路径前缀
```

## 部署架构

### 服务依赖关系

```mermaid
graph TD
    A[Nginx代理] --> B[CRM前端]
    A --> C[CRM后端]
    A --> D[OA系统]
    A --> E[ERP系统]
    
    B --> C
    C --> F[MySQL数据库]
    C --> G[Redis缓存]
    D --> F
    E --> F
    E --> G
```

### 网络架构

```yaml
# 所有服务共享business-network网络
# 支持服务间通过容器名直接通信
networks:
  business-network:
    subnet: 172.20.0.0/16
```

### 数据持久化

```yaml
# 卷挂载策略
volumes:
  mysql-data:           # 数据库数据 (共享)
  redis-data:           # 缓存数据 (共享)  
  crm-backend-logs:     # CRM后端日志
  crm-backend-files:    # CRM文件存储
```

## 常用操作

### 管理脚本命令

```bash
# 启动服务
./start-crm-local.sh start

# 停止服务  
./start-crm-local.sh stop

# 重启服务
./start-crm-local.sh restart

# 查看状态
./start-crm-local.sh status

# 查看日志
./start-crm-local.sh logs

# 清理数据 (慎用)
./start-crm-local.sh clean
```

### Docker命令

```bash
# 查看容器状态
docker ps | grep crm

# 查看容器日志
docker logs crm-backend-local -f
docker logs crm-frontend-local -f

# 进入容器调试
docker exec -it crm-backend-local bash
docker exec -it crm-mysql-local mysql -uroot -p

# 构建镜像
docker build -t crm-backend:latest ./yshop-crm/yshop-server
docker build -t crm-frontend:latest ./yshop-crm-vue
```

### 数据库操作

```bash
# 连接数据库
docker exec -it crm-mysql-local mysql -ucrm_user -pCRM_Prod_Pass_2025 yshop_crm

# 备份数据库
docker exec crm-mysql-local mysqldump -uroot -pmysql_pass_w0rd yshop_crm > backup.sql

# 恢复数据库
docker exec -i crm-mysql-local mysql -uroot -pmysql_pass_w0rd yshop_crm < backup.sql
```

## 故障排查

### 常见问题

1. **服务启动失败**
   ```bash
   # 检查日志
   docker compose -f docker-compose.crm-local.yml logs
   
   # 检查端口占用
   netstat -tlnp | grep -E ':(3306|6379|48081|8081)'
   ```

2. **数据库连接失败**
   ```bash
   # 检查MySQL是否启动
   docker ps | grep mysql
   
   # 检查网络连通性
   docker exec crm-backend-local ping mysql
   ```

3. **内存不足**
   ```bash
   # 减少JVM内存使用
   export JAVA_OPTS="-Xms256m -Xmx512m"
   
   # 检查系统资源
   docker stats
   ```

### 日志查看

```bash
# 应用日志
docker exec crm-backend-local tail -f /app/logs/application.log

# 容器日志
docker logs crm-backend-local --tail=100 -f

# 多服务日志
docker compose -f docker-compose.crm-local.yml logs -f
```

## 生产环境部署

### 更新Linux配置

```bash
# 使用Linux服务器版本配置
cp docker-compose.local.yml docker-compose.linux.yml

# 修改卷挂载为bind mount
# 参考现有的docker-compose.linux.yml格式
```

### SSL证书配置

```bash
# 添加CRM域名到证书申请
# 修改deploy/deploy.sh中的域名列表
-d crm.llszone.com
```

### 生产优化

```yaml
# 调整资源限制
deploy:
  resources:
    limits:
      memory: 2G
      cpus: '1.5'
    reservations:
      memory: 1G
      cpus: '0.5'
```

## 默认账号

| 系统 | 用户名 | 密码 | 说明 |
|------|--------|------|------|
| CRM管理后台 | admin | admin123 | 超级管理员 |
| 数据库监控 | druid | druid123 | Druid监控 |
| MySQL root | root | mysql_pass_w0rd | 数据库管理 |

## 技术支持

- **文档**: 参考项目README.md
- **问题反馈**: 通过Issue提交
- **技术交流**: QQ群 544263002

---

**注意**: 本配置基于现有的多服务架构设计，遵循**单一职责原则**和**开闭原则**，通过复用现有基础设施来降低部署复杂度。 