defmodule NotifyGateWeb.AuthController do
  use NotifyGateWeb, :controller
  use AshAuthentication.Phoenix.Controller

  require Ash.Query

  def success(conn, activity, user, _token) do
    return_to = get_session(conn, :return_to) || ~p"/dashboard/setup"

    message =
      case activity do
        {:confirm_new_user, :confirm} -> "Your email address has now been confirmed"
        {:password, :reset} -> "Your password has successfully been reset"
        _ -> "You are now signed in"
      end

    conn
    |> delete_session(:return_to)
    |> store_in_session(user)
    |> assign(:current_user, user)
    |> put_flash(:info, message)
    |> redirect(to: return_to)
  end

  def failure(conn, _activity, _reason) do
    conn
    |> put_flash(:error, "Incorrect email or password")
    |> redirect(to: ~p"/login")
  end

  def sign_out(conn, _params) do
    conn
    |> clear_session(:notify_gate)
    |> put_flash(:info, "You are now signed out")
    |> redirect(to: ~p"/login")
  end

  def password_success(conn, %{"user_id" => user_id, "token" => token}) do
    case NotifyGate.Accounts.User
         |> Ash.Query.filter(id == ^user_id)
         |> Ash.Query.set_context(%{private: %{ash_authentication?: true}})
         |> Ash.read_one() do
      {:ok, user} when not is_nil(user) ->
        user_with_token = Map.put(user, :__metadata__, %{token: token})
        success(conn, {:password, :sign_in}, user_with_token, token)

      _ ->
        conn
        |> put_flash(:error, "User not found")
        |> redirect(to: ~p"/login")
    end
  end
end
