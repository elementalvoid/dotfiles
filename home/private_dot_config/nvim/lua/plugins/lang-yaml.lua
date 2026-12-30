return {
  {
    -- YAML support for JSON Schemas
    "someone-stole-my-name/yaml-companion.nvim",
    dependencies = {
      { "nvim-telescope/telescope.nvim" },
    },
    lazy = true,
    keys = {
      { "<leader>yS", "<cmd>Telescope yaml_schema<cr>", desc = "Set YAML Schema" },
      {
        "<leader>ys",
        function()
          local schema = require("yaml-companion").get_buf_schema(0)
          if schema then
            require("noice").notify(string.format("Schema: %s", schema.result[1].name), "info")
          else
            require("noice").notify("Schema not detected!", "info")
          end
        end,
        desc = "Show the detected YAML Schema",
      },
    },
    config = function()
      require("telescope").load_extension("yaml_schema")
    end,
  },
  {
    -- Add yaml-companion hooks to LazyVim's yamlls instead of starting a second client.
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      local cfg = require("yaml-companion").setup({
        lspconfig = {
          settings = {
            yaml = {
              format = {
                enable = true,
              },
              hover = true,
              schemaDownload = {
                enable = true,
              },
              -- yamlls returns schema names only for its own SchemaStore catalog; the picker needs names.
              schemaStore = {
                enable = true,
                url = "https://www.schemastore.org/api/json/catalog.json",
              },
              schemas = {},
              -- CloudFormation short-form intrinsic functions.
              customTags = {
                "!And sequence",
                "!Base64",
                "!Cidr sequence",
                "!Condition",
                "!Equals sequence",
                "!FindInMap sequence",
                "!GetAZs",
                "!GetAtt",
                "!GetAtt sequence",
                "!If sequence",
                "!ImportValue",
                "!Join sequence",
                "!Not sequence",
                "!Or sequence",
                "!Ref",
                "!Select sequence",
                "!Split sequence",
                "!Sub",
                "!Sub sequence",
                "!Transform mapping",
              },
              validate = true,
            },
          },
        },
      })
      opts.servers.yamlls = vim.tbl_deep_extend("force", opts.servers.yamlls or {}, cfg)
      -- Drop LazyVim's SchemaStore.nvim injection: its schemas have no names.
      opts.servers.yamlls.before_init = nil
    end,
  },
}
