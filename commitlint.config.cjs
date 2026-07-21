module.exports = {
  extends: ['@commitlint/config-conventional'],
  rules: {
    // 提交类型必须是下列类型之一。
    'type-enum': [
      2,
      'always',
      [
        'feat', // 新增功能
        'fix', // 修复问题
        'docs', // 修改文档
        'style', // 调整代码格式，不改变代码逻辑
        'refactor', // 重构代码，不新增功能或修复问题
        'perf', // 性能优化
        'test', // 新增或修改测试
        'build', // 修改构建系统或外部依赖
        'ci', // 修改持续集成配置
        'chore', // 其他不影响业务代码的维护工作
        'revert', // 回滚之前的提交
      ],
    ],
    // 提交类型不能为空，例如：feat、fix。
    'type-empty': [2, 'never'],
    // 冒号后的提交描述不能为空。
    'subject-empty': [2, 'never'],
    // 提交标题总长度不能超过 100 个字符。
    'header-max-length': [2, 'always', 100],
  },
};
