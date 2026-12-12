# 检查实际工作流，避免触发器或权限意外扩大。
require 'yaml'
def workflow(name)
  YAML.load_file(".github/workflows/#{name}.yml")
end

ci = workflow('ci')
events = ci['on'] || ci[true]
abort 'CI 触发器' unless events.keys.sort == %w[pull_request push workflow_call workflow_dispatch] &&
  events['push'] == {'branches' => ['main']} && events['pull_request'].nil?
abort 'CI 权限' unless ci['permissions'] == {'contents' => 'read'} &&
  ci['jobs'].values.none? { |job| job.key?('permissions') }

release = workflow('release')
inputs = (release['on'] || release[true]).fetch('workflow_dispatch').fetch('inputs')
abort '默认必须预演' unless inputs.dig('publish','default') == false
publish = release.fetch('jobs').fetch('publish')
abort '发布门控' unless publish['needs'] == %w[prepare checks] &&
  publish['if'] == "inputs.publish && github.ref == 'refs/heads/main'" &&
  release.dig('jobs','checks','uses') == './.github/workflows/ci.yml'

repair = workflow('repair')
jobs = repair['jobs']
abort '修复权限' unless repair['permissions'] == {} &&
  jobs.dig('verify','permissions') == {'contents'=>'read'} &&
  jobs.dig('generate','permissions').values.uniq == ['read'] &&
  jobs.dig('propose','needs') == %w[generate verify] &&
  jobs.dig('propose','permissions').select { |_, v| v == 'write' }.keys.sort == %w[contents pull-requests]
jobs.each_value do |job|
  abort '禁止持久化凭据' unless job['steps'].first.dig('with','persist-credentials') == false
end
