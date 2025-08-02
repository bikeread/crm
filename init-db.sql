-- ================================
-- 多服务数据库初始化脚本
-- 使用策略模式支持不同服务的数据库隔离
-- ================================

-- 创建OA系统数据库和用户
CREATE DATABASE IF NOT EXISTS `oasys` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'oa_user'@'%' IDENTIFIED BY 'OA_Prod_Pass_2025';
GRANT ALL PRIVILEGES ON `oasys`.* TO 'oa_user'@'%';

-- 创建ERP系统数据库和用户  
CREATE DATABASE IF NOT EXISTS `jsh_erp` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'erp_user'@'%' IDENTIFIED BY 'ERP_Prod_Pass_2025';
GRANT ALL PRIVILEGES ON `jsh_erp`.* TO 'erp_user'@'%';

-- 创建CRM系统数据库和用户
CREATE DATABASE IF NOT EXISTS `yshop_crm` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'crm_user'@'%' IDENTIFIED BY 'CRM_Prod_Pass_2025';
GRANT ALL PRIVILEGES ON `yshop_crm`.* TO 'crm_user'@'%';

-- 刷新权限
FLUSH PRIVILEGES;

-- ================================
-- 输出初始化完成信息
-- ================================
SELECT 'Database initialization completed successfully!' AS message; 
-- CRM数据库初始化脚本 (追加到init-db.sql)
-- 为CRM系统导入完整数据库结构和数据

USE yshop_crm;

-- 设置SQL模式和编码
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- 数据将通过后续步骤导入
-- 请手动导入 yshop-crm/sql/yshop-crm.sql 文件

SELECT 'CRM database structure initialized. Please import yshop-crm.sql manually.' AS message;

