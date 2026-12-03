vim.filetype.add {
  extension = {
    props = "xml",
    gotmpl = "gotmpl",
    podspec = "ruby",
  },
  filename = {
    ["qwerty.txt"] = "kinesis",
    ["dvorak.txt"] = "kinesis",
    [".envrc"] = "sh",
    Podfile = "ruby",
  },
  pattern = {
    [".*/templates/.*%.tpl"] = "helm",
    [".*/templates/.*%.ya?ml"] = "helm",
    ["helmfile.*%.ya?ml"] = "helm",
  },
}
