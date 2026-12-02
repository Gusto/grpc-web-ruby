# frozen_string_literal: true

require "digest"
require "json"
require "net/http"
require "rubygems/package"
require "tmpdir"
require_relative "../lib/grpc_web/version"

# Creates the GitHub release for a version that release.yml has published to RubyGems. It runs
# locally, not in release.yml, because the org's IP allow list blocks GitHub API calls from
# GitHub-hosted runners.
module GitHubRelease
  REPO = "Gusto/grpc-web-ruby"

  class << self
    def create(version, dry_run:)
      tag = "v#{version}"
      fetch_tag(tag)

      Dir.mktmpdir do |dir|
        notes_path = File.join(dir, "notes.md")
        File.write(notes_path, changelog_section(version))

        gem_path = File.join(dir, "grpc-web-#{version}.gem")
        File.binwrite(gem_path, download("https://rubygems.org/downloads/#{File.basename(gem_path)}"))
        verify_gem(gem_path, version, tag)

        command = [
          "gh", "release", "create", tag, gem_path,
          "--repo", REPO, "--verify-tag", "--title", tag, "--notes-file", notes_path,
        ]
        if dry_run
          puts File.read(notes_path), "", "Would run: #{command.join(' ')}"
        else
          system(*command, exception: true)
        end
      end
    end

    private

    # Fails if the local tag points somewhere other than origin's.
    def fetch_tag(tag)
      git("fetch", "--no-tags", "origin", "refs/tags/#{tag}:refs/tags/#{tag}")
    end

    # The version's heading, through to the next version heading.
    def changelog_section(version)
      lines = File.readlines(File.expand_path("../CHANGELOG.md", __dir__))
      start = lines.index { it.match?(/\A\#{1,2} \[#{Regexp.escape(version)}\]/) }
      abort("CHANGELOG.md has no heading for [#{version}]") unless start

      rest = lines[(start + 1)..].take_while { !it.match?(/\A\#{1,2} /) }
      "#{[lines[start], *rest].join.strip}\n"
    end

    # Checks the gem is the one RubyGems published, and that it was built from the tag.
    def verify_gem(gem_path, version, tag)
      api_url = "https://rubygems.org/api/v2/rubygems/grpc-web/versions/#{version}.json"
      expected_sha = JSON.parse(download(api_url)).fetch("sha")
      unless Digest::SHA256.file(gem_path).hexdigest == expected_sha
        abort("The downloaded gem's SHA-256 doesn't match RubyGems'")
      end

      Dir.mktmpdir do |dir|
        Gem::Package.new(gem_path).extract_files(dir)
        gem_files = Dir.glob("**/*", base: dir).select { File.file?(File.join(dir, it)) }
        gem_files.each do |path|
          next if File.binread(File.join(dir, path)) == git("show", "#{tag}:#{path}")

          abort("#{path} in the gem differs from #{tag}")
        end
        missing = git("ls-tree", "-r", "--name-only", tag, "lib").split("\n") - gem_files
        abort("The gem is missing files from #{tag}: #{missing.join(', ')}") if missing.any?
      end
    end

    def download(url, redirects_left: 5)
      response = Net::HTTP.get_response(URI(url))
      if response.is_a?(Net::HTTPRedirection) && redirects_left.positive?
        return download(response["location"], redirects_left: redirects_left - 1)
      end

      response.value
      response.body
    end

    def git(*args)
      output = IO.popen(["git", *args], "rb", err: File::NULL, &:read)
      abort("git #{args.join(' ')} failed") unless Process.last_status.success?
      output
    end
  end
end

desc "Create the GitHub release for a published version (default: version.rb). DRY_RUN=1 previews."
task :github_release, [:version] do |_task, args|
  GitHubRelease.create(args[:version] || GRPCWeb::VERSION, dry_run: ENV["DRY_RUN"] == "1")
end
