defmodule GetInTouchWeb.DevContactHTML do
  @moduledoc "The dev stand-in for the static site's contact form."
  use GetInTouchWeb, :html

  embed_templates "dev_contact_html/*"
end
