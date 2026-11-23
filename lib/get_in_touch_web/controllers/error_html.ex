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

    error_page(Map.merge(assigns, %{status: status, de: de, en: en}))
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
      </head>
      <body>
        <main id={"error-#{@status}"} class="mx-auto max-w-2xl space-y-10 px-4 py-20 sm:px-6 lg:px-8">
          <p class="text-sm font-semibold text-zinc-500">{@status}</p>
          <section class="space-y-2">
            <h1 class="text-3xl font-semibold tracking-tight text-zinc-900">{elem(@de, 0)}</h1>
            <p :if={elem(@de, 1) != ""} class="text-zinc-600">{elem(@de, 1)}</p>
          </section>
          <section lang="en" class="space-y-2">
            <h2 class="text-2xl font-semibold tracking-tight text-zinc-900">{elem(@en, 0)}</h2>
            <p :if={elem(@en, 1) != ""} class="text-zinc-600">{elem(@en, 1)}</p>
          </section>
        </main>
      </body>
    </html>
    """
  end
end
