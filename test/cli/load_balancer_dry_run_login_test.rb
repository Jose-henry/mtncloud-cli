require 'lb_test_support'
require 'readline'

# A dry run of a load balancer command, through the real connection method (lb_connect is not
# replaced here), with a remote configured but no saved login: it prints the request for the
# selected remote and never prompts, never reads or requests credentials, and sends nothing.
class LoadBalancerDryRunLoginTest < Test::Unit::TestCase
  include LbTestSupport

  REMOTES = {
    staging: {name: 'staging', url: 'https://staging.example.test', active: true},
    prod: {name: 'prod', url: 'https://prod.example.test', active: false},
  }

  def setup
    @restore = []
    forbid(MtnCloud::RestClient, :execute) {|*_a| raise "a dry run must not send requests" }
    forbid(MtnCloud::Cli::Credentials, :new) {|*_a| raise "a dry run must not read or request credentials" }
    forbid(MtnCloud::Cli::OptionTypes, :prompt) {|*_a| raise "a dry run must not prompt" }
    forbid(Readline, :readline) {|*_a| raise "a dry run must not prompt" }
    stub_remotes(REMOTES)
  end

  def teardown
    @restore.reverse_each(&:call)
  end

  # Replaces a singleton method for this test, restoring the original afterwards.
  def forbid(target, name, &block)
    original = target.singleton_class.instance_method(name) if target.singleton_class.method_defined?(name)
    target.define_singleton_method(name, &block)
    @restore << lambda do
      if original
        target.define_singleton_method(name, original)
      else
        target.singleton_class.send(:remove_method, name)
      end
    end
  end

  def stub_remotes(remotes)
    forbid(MtnCloud::Cli::Remote, :appliances) { remotes }
    forbid(MtnCloud::Cli::Remote, :load_active_remote) { remotes.values.find {|r| r[:active] } }
    forbid(MtnCloud::Cli::Remote, :load_remote) {|name| remotes[name.to_s.to_sym] }
  end

  def dry(klass, sub, args)
    capture_output { klass.new.send(sub, args + ['-d']) }
  end

  def test_the_current_remote_is_previewed_without_a_login
    output, result = dry(MtnCloud::Cli::LoadBalancers, :list, ['--network', 'app-net'])
    assert_equal [0, nil], result
    assert_match(%r{^POST https://staging\.example\.test/api/tasks/\{lboperate\.terraform\}/execute$}, output)
    assert_match(/"networkId": "<unresolved network name: app-net>"/, output)
    assert_no_match(/Authorization|Bearer/i, output, "a preview carries no credentials")
  end

  def test_the_selected_remote_or_remote_url_is_respected
    output, = dry(MtnCloud::Cli::LoadBalancers, :get, ['web-lb', '--network', '114', '-r', 'prod'])
    assert_match(%r{^POST https://prod\.example\.test/api/tasks/}, output)
    output, = dry(MtnCloud::Cli::LoadBalancerPools, :list, ['web-lb', '--network', '114', '--remote-url', 'https://adhoc.example.test/'])
    assert_match(%r{^POST https://adhoc\.example\.test/api/tasks/}, output)
  end

  def test_every_command_previews_without_a_login
    [[MtnCloud::Cli::LoadBalancers, :floating_ip_options, []], [MtnCloud::Cli::LoadBalancerListeners, :get, ['web-lb', 'http']],
     [MtnCloud::Cli::LoadBalancerMembers, :list, ['web-lb', 'web']], [MtnCloud::Cli::LoadBalancerMonitors, :list, ['web-lb']],
     [MtnCloud::Cli::LoadBalancerL7Policies, :list, ['web-lb', 'http']]].each do |klass, sub, args|
      output, result = dry(klass, sub, args + ['--network', '114'])
      assert_equal [0, nil], result, "#{klass} #{sub}"
      assert_match(%r{^POST https://staging\.example\.test/api/tasks/}, output, "#{klass} #{sub}")
    end
  end

  def test_a_missing_remote_is_reported_not_prompted_for
    err = assert_raise(MtnCloud::Cli::CommandError) { dry(MtnCloud::Cli::LoadBalancers, :list, ['--network', '114', '-r', 'nope']) }
    assert_match(/Remote appliance not found by the name 'nope'/, err.message)
    stub_remotes({})
    err = assert_raise(MtnCloud::Cli::CommandError) { dry(MtnCloud::Cli::LoadBalancers, :list, ['--network', '114']) }
    assert_match(/No remote appliances exist/, err.message)
  end

  def test_without_a_dry_run_the_normal_login_path_is_used
    command = MtnCloud::Cli::LoadBalancers.new
    command.define_singleton_method(:establish_remote_appliance_connection) {|_o| raise "normal login path" }
    err = assert_raise(RuntimeError) { capture_output { command.list(['--network', '114']) } }
    assert_equal "normal login path", err.message
  end
end
