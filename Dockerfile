FROM ruby:3.4.13

# ARG, not ENV, so these quiet only the build and stay out of the spec containers.
ARG DEBIAN_FRONTEND=noninteractive
ARG NPM_CONFIG_UPDATE_NOTIFIER=false

# Install Node, Yarn (but don't set version berry yet - that creates package.json in cwd)
COPY docker/install-node.sh /tmp/
RUN bash /tmp/install-node.sh \
  && npm i -g corepack \
  && corepack enable \
  && corepack prepare yarn

# Set up the project home directory
RUN mkdir /app
WORKDIR /app

# Now set yarn version in /app to avoid creating /package.json at root
RUN yarn set version berry \
  && yarn config set --home enableTelemetry 0

# Add the Gemfiles and cache results of bundle install. Each appraisal's gems are installed side by
# side, so commands in the container need bundle exec to load the right ones.
COPY .ruby-version grpc-web.gemspec Gemfile Gemfile.lock /app/
COPY gemfiles/ /app/gemfiles/
COPY lib/grpc_web/version.rb /app/lib/grpc_web/

RUN gem install bundler \
 && for gemfile in Gemfile gemfiles/*.gemfile; do \
      BUNDLE_GEMFILE="$gemfile" bundle install -j4 --retry 3 || exit 1; \
    done \
 # Remove unneeded files (cached *.gem, *.o, *.c)
 && rm -rf /usr/local/bundle/cache/*.gem
