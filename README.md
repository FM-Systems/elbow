# Elbow

Elbow is a Capistrano plugin for deploying to an AWS Elastic Load Balancer (ELB)

In the cloud, your web instances are forever changing. This Gem allows you to define in
your cap file that a host is using an ELB and it will detect the EC2 instances and deploy
your app to each of them.

Forked from terrorhawks/elbow, adapted to handle ALB (ELBv2) load balancers and aws-sdk v3.
Version 1.0 targets Capistrano 3; use 0.0.8 for Capistrano 2.

## Installation

Add this line to your application's Gemfile:

    gem 'elbow'

And then execute:

    $ bundle

Or install it yourself as:

    $ gem install elbow

## Usage

In your `Capfile`

    require 'elbow/capistrano'

AWS credentials are taken from these settings when present, otherwise from the SDK's usual chain (env, ~/.aws, instance role)

    set :aws_access_key_id, 'YOUR_ACCESS_KEY_ID'
    set :aws_secret_access_key, 'YOUR_SECRET_ACCESS_KEY'
    set :aws_session_token, 'YOUR_SESSION_TOKEN' # optional, for temporary credentials

Tell `elbow` that a host is using an ELB by specifying the `elastic_load_balancer`
configuration in your `deploy.rb` or stage file. The first argument is the host name, followed
by a list of roles and any server properties.

    elastic_load_balancer example.com, :app, :web
    elastic_load_balancerV2 example.com, :app, :web (for ALB/ELBv2)
    elastic_load_balancerV2_single_instance example.com, :db, primary: true

Pass server properties as bare keywords (`primary: true`), not a braced hash
(`{ primary: true }`) — Ruby 3 treats a braced hash as another role.

Only running instances are registered, and the deploy fails if the load balancer has none.

The host name is expected to be a CNAME for the ELB public DNS, as such a DNS looked is
performed against the host name.

The region comes from `AWS_REGION` / `AWS_DEFAULT_REGION`. You can use a
different region by setting the following in your `deploy.rb`

    set :aws_region, 'ap-southeast-2'


## Contributing

1. Fork it
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Commit your changes (`git commit -am 'Added some feature'`)
4. Push to the branch (`git push origin my-new-feature`)
5. Create new Pull Request
