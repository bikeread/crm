# 多阶段构建：构建阶段
FROM node:18-alpine AS builder

# 彻底清除所有代理配置，避免Docker daemon代理干扰npm
ENV HTTP_PROXY=
ENV HTTPS_PROXY=
ENV http_proxy=
ENV https_proxy=
ENV NO_PROXY=
ENV no_proxy=

# 设置工作目录
WORKDIR /app

# 设置npm镜像源（仅基本配置，兼容Node 18）
RUN npm config set registry https://registry.npmmirror.com/ && \
    npm cache clean --force

# 复制package文件，利用Docker缓存
COPY package*.json ./

# 安装依赖（使用legacy-peer-deps解决版本冲突，跳过audit）
RUN npm install --legacy-peer-deps --no-audit

# 复制源代码
COPY . .

# 构建生产版本
RUN npm run build:prod

# 生产阶段：nginx
FROM nginx:alpine

# 删除nginx默认页面
RUN rm -rf /usr/share/nginx/html/*

# 复制构建产物
COPY --from=builder /app/dist-prod /usr/share/nginx/html

# 复制nginx配置
COPY nginx.conf /etc/nginx/nginx.conf

# 暴露端口
EXPOSE 80

# 启动nginx
CMD ["nginx", "-g", "daemon off;"] 