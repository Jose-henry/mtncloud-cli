require 'lb_test_support'

# CSV from the load balancer commands, parsed back with a CSV parser, must hold exactly the records
# the same command gives as JSON: one row per record, one column per field, every cell intact,
# even when values hold the delimiter, quotes or line breaks, or are nested objects. Checked with
# the default delimiter and with --delimiter.
class LoadBalancerCsvTest < Test::Unit::TestCase
  include LbTestSupport

  HOSTILE = "front, door; \"main\"\tentry\nsecond line"

  DELIMITERS = {',' => [], ';' => ['--delimiter', ';'], "\t" => ['--delimiter', "\t"]}

  # A read whose free text holds every character that can break a CSV row.
  def hostile_read_answer
    answer = read_answer({'description' => HOSTILE, 'tags' => ['prod', 'a,b', 'q"t']})
    lb = answer['result']['loadbalancer']
    lb['pools'][0]['members'][1]['name'] = HOSTILE
    lb['listeners'][1]['l7policies_expanded'][1]['description'] = HOSTILE
    lb['listeners'][1]['l7policies_expanded'][0]['rules_expanded'][0]['value'] = "/api, \"v2\"\n"
    answer
  end

  def hostile_list_answer
    list_answer([list_row('description' => HOSTILE), list_row('id' => OTHER_LB_ID, 'name' => 'b, "c"', 'description' => '')])
  end

  def run_command(klass, sub, args, answers, format)
    command, = build_lb_command(klass, answers)
    output, result = capture_output { command.send(sub, args + ['--network', '114'] + format) }
    assert_equal [0, nil], result
    output
  end

  # What a CSV cell holds for a JSON value: strings as they are, anything else as JSON.
  def cell(value)
    value.is_a?(String) ? value : JSON.generate(value)
  end

  # The command's CSV, parsed, must equal its JSON records cell for cell.
  def assert_round_trip(klass, sub, args, answers, key)
    json = JSON.parse(run_command(klass, sub, args, answers, ['-j']))
    records = [json[key]].flatten
    columns = records.flat_map(&:keys).uniq
    expected = [columns] + records.collect {|r| columns.collect {|c| cell(r[c]) } }
    DELIMITERS.each do |delim, flags|
      output = run_command(klass, sub, args, answers, ['--csv'] + flags)
      parsed = parse_csv(output, delim)
      assert_equal expected.size, parsed.size, "#{klass} #{sub} #{delim.inspect}: one row per record"
      assert_equal expected, parsed, "#{klass} #{sub} #{delim.inspect}"
      assert_nothing_hidden(output)
    end
    expected
  end

  def test_list_round_trips
    rows = assert_round_trip(MtnCloud::Cli::LoadBalancers, :list, [], {'list' => hostile_list_answer}, 'loadbalancers')
    assert_equal HOSTILE, rows[1][rows[0].index('description')]
    assert_equal 'b, "c"', rows[2][rows[0].index('name')]
  end

  def test_get_round_trips_with_nested_listeners_and_pools
    rows = assert_round_trip(MtnCloud::Cli::LoadBalancers, :get, ['web-lb'], {'read' => hostile_read_answer}, 'loadbalancer')
    header, row = rows
    assert_equal HOSTILE, row[header.index('description')]
    assert_equal ['prod', 'a,b', 'q"t'], JSON.parse(row[header.index('tags')])
    listeners = JSON.parse(row[header.index('listeners')])
    assert_equal "/api, \"v2\"\n", listeners[1]['l7policies_expanded'][0]['rules_expanded'][0]['value']
  end

  def test_pieces_round_trip
    answers = {'read' => hostile_read_answer}
    rows = assert_round_trip(MtnCloud::Cli::LoadBalancerMembers, :list, ['web-lb', 'web'], answers, 'members')
    assert_include rows.collect {|r| r[rows[0].index('name')] }, HOSTILE
    rows = assert_round_trip(MtnCloud::Cli::LoadBalancerL7Policies, :list, ['web-lb', 'http'], answers, 'l7policies')
    assert_equal HOSTILE, rows[1][rows[0].index('description')]
    assert_round_trip(MtnCloud::Cli::LoadBalancerPools, :get, ['web-lb', 'web'], answers, 'pool')
    assert_round_trip(MtnCloud::Cli::LoadBalancerListeners, :list, ['web-lb'], answers, 'listeners')
    assert_round_trip(MtnCloud::Cli::LoadBalancerMonitors, :list, ['web-lb'], answers, 'monitors')
  end

  def test_floating_ip_options_round_trip
    command, = build_lb_command(MtnCloud::Cli::LoadBalancers, {'fip-options' => fip_answer})
    output, = capture_output { command.floating_ip_options(['--network', '114', '--csv']) }
    header, row = parse_csv(output)
    assert_equal %w[floatingIpPools availableFloatingIps networkAccess], header
    assert_equal 'public-a', JSON.parse(row[0])[0]['name']
  end

  def test_unchecked_health_round_trips
    rows = assert_round_trip(MtnCloud::Cli::LoadBalancers, :get, ['web-lb'], {'read' => health_unchecked_answer}, 'loadbalancer')
    assert_equal 'Get status tree failed: the load balancer service timed out', rows[1][rows[0].index('health_error')]
  end
end
