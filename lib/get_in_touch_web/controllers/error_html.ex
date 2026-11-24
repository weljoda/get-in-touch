defmodule GetInTouchWeb.ErrorHTML do
  @moduledoc """
  Error pages for HTML requests (see `render_errors` in `config/config.exs`).

  An error page can't know the visitor's language (a 404 may not even have a
  locale in its path), so it says everything in German and English.
  """
  use GetInTouchWeb, :html

  @texts %{
    "404" =>
      {{"Seite nicht gefunden", "Diese Adresse gibt es nicht (mehr)."},
       {"Page not found", "This address doesn't exist (anymore)."}},
    "500" =>
      {{"Etwas ist schiefgelaufen", "Bitte versuch es später noch einmal."},
       {"Something went wrong", "Please try again later."}}
  }

  def render(template, assigns) do
    status = template |> String.split(".") |> hd()

    {de, en} =
      Map.get_lazy(@texts, status, fn ->
        message = Phoenix.Controller.status_message_from_template(template)
        {{message, ""}, {message, ""}}
      end)

    error_page(Map.merge(assigns, %{status: status, de: de, en: en, site: GetInTouchWeb.Site.fetch!()}))
  end

  defp error_page(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="de">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{elem(@de, 0)} · {elem(@en, 0)}</title>
        <link rel="stylesheet" href={~p"/assets/css/app.css"} />
        <link :if={theme_css = GetInTouchWeb.Theme.css_url!()} rel="stylesheet" href={theme_css} />
      </head>
      <body class="gi-page">
        <header class="gi-header">
          <div class="gi-header-inner">
            <GetInTouchWeb.Layouts.brand site={@site} />
          </div>
        </header>
        <main id={"error-#{@status}"} class="gi-main gi-error">
          <p class="gi-error-status">{@status}</p>
          <section class="gi-intro">
            <h1 class="gi-title">{elem(@de, 0)}</h1>
            <p :if={elem(@de, 1) != ""} class="gi-lead">{elem(@de, 1)}</p>
          </section>
          <section lang="en" class="gi-intro">
            <h2 class="gi-title gi-title-sm">{elem(@en, 0)}</h2>
            <p :if={elem(@en, 1) != ""} class="gi-lead">{elem(@en, 1)}</p>
          </section>
        </main>
        <GetInTouchWeb.Layouts.site_footer site={@site} locale="de" />
      </body>
    </html>
    """
  end
end
