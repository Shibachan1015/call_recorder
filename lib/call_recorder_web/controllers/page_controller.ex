defmodule CallRecorderWeb.PageController do
  use CallRecorderWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
