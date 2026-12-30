return {
  {
    "mfussenegger/nvim-jdtls",
    opts = function(_, opts)
      -- Keep .project/.classpath/.settings in the jdtls workspace, not the repo.
      -- jdtls reads this only as a JVM system property, not as an LSP setting.
      table.insert(opts.cmd, "--jvm-arg=-Djava.import.generatesMetadataFilesAtProjectRoot=false")
      -- jdtls needs Java 21+. Do not use a per-project JAVA_HOME (for example, 17 in mise.local.toml).
      table.insert(opts.cmd, "--java-executable=" .. vim.fn.expand("~/.local/share/mise/installs/java/global/bin/java"))
      opts.settings = vim.tbl_deep_extend("force", opts.settings or {}, {
        java = {
          -- Import Android Gradle projects (com.android.application/library).
          -- Requires `export ANDROID_HOME="$HOME/Library/Android/sdk"`
          jdt = { ls = { androidSupport = { enabled = true } } },
          -- Gradle uses the JDK from JAVA_HOME. Set it per project with mise.local.toml.
          -- Gradle 9.1 cannot compile build scripts on JDK 26. AGP 8.x needs JDK 17+.
          import = { gradle = { java = { home = vim.env.JAVA_HOME } } },
        },
      })
    end,
  },
}
