require "resolv"
require "capistrano/dsl"
require "aws-sdk-ec2"
require "aws-sdk-elasticloadbalancing"
require "aws-sdk-elasticloadbalancingv2"

# Registers the EC2 instances behind a load balancer as Capistrano servers. The name given is expected to be a
# CNAME for the load balancer's DNS name.
module Elbow
  module Capistrano
    # Classic ELB
    def elastic_load_balancer(name, *roles, **properties)
      Elbow::Capistrano.instances(name).each { |instance| server(Elbow::Capistrano.hostname(instance), roles: roles, **properties) }
    end

    def elastic_load_balancer_single_instance(name, *roles, **properties)
      server(Elbow::Capistrano.hostname(Elbow::Capistrano.instances(name).first), roles: roles, **properties)
    end

    # ALB/NLB (ELBv2)
    def elastic_load_balancerV2(name, *roles, **properties)
      Elbow::Capistrano.instances_v2(name).each { |instance| server(Elbow::Capistrano.hostname(instance), roles: roles, **properties) }
    end

    def elastic_load_balancerV2_single_instance(name, *roles, **properties)
      server(Elbow::Capistrano.hostname(Elbow::Capistrano.instances_v2(name).first), roles: roles, **properties)
    end

    class << self
      include ::Capistrano::DSL

      def instances(name)
        cname = find_cname(name)
        elb = Aws::ElasticLoadBalancing::Client.new(client_options)
        load_balancer = elb.describe_load_balancers.load_balancer_descriptions.find { |lb| lb.dns_name.casecmp?(cname) }
        raise "EC2 Load Balancer not found for #{name} in region #{region}" if load_balancer.nil?

        describe_instances(name, load_balancer.instances.map(&:instance_id))
      end

      def instances_v2(name)
        cname = find_cname(name)
        elb = Aws::ElasticLoadBalancingV2::Client.new(client_options)
        load_balancer = elb.describe_load_balancers.load_balancers.find { |lb| lb.dns_name.casecmp?(cname) }
        raise "EC2 Load Balancer not found for #{name} in region #{region}" if load_balancer.nil?

        target_group = elb.describe_target_groups(load_balancer_arn: load_balancer.load_balancer_arn).target_groups.first
        raise "EC2 Target Group not found for #{name} in region #{region}" if target_group.nil?

        describe_instances(name, elb.describe_target_health(target_group_arn: target_group.target_group_arn).target_health_descriptions.map { |desc| desc.target.id })
      end

      def hostname(instance)
        instance.public_dns_name.to_s.empty? ? instance.private_ip_address : instance.public_dns_name
      end

      private

      def describe_instances(name, instance_ids)
        instances = if instance_ids.empty?
          []
        else
          Aws::EC2::Client.new(client_options)
            .describe_instances(instance_ids: instance_ids, filters: [{ name: "instance-state-name", values: ["running"] }])
            .reservations.flat_map(&:instances).sort_by(&:instance_id)
        end
        raise "No running instances found for #{name} in region #{region}" if instances.empty?

        instances
      end

      def find_cname(name)
        Resolv::DNS.open { |dns| dns.getresource(name, Resolv::DNS::Resource::IN::CNAME).name.to_s }
      rescue Resolv::ResolvError
        raise "#{name} is not a CNAME"
      end

      def region = fetch(:aws_region) { ENV["AWS_REGION"] || ENV["AWS_DEFAULT_REGION"] }

      # Explicit keys when they're set, otherwise the SDK's own credential chain (instance role, ~/.aws, env)
      def client_options
        options = { region: region }
        access_key_id = fetch(:aws_access_key_id).to_s
        if access_key_id != ""
          secret_access_key = fetch(:aws_secret_access_key).to_s
          raise ":aws_access_key_id is set but :aws_secret_access_key is not" if secret_access_key == ""

          session_token = fetch(:aws_session_token).to_s
          options[:credentials] = Aws::Credentials.new(access_key_id, secret_access_key, session_token == "" ? nil : session_token)
        end
        options
      end
    end
  end
end

extend Elbow::Capistrano
