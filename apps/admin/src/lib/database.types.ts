export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[];

export type Database = {
  api: {
    Tables: {
      [_ in never]: never;
    };
    Views: {
      [_ in never]: never;
    };
    Functions: {
      accept_offer: {
        Args: { idempotency_key: string; offer_id: string };
        Returns: Json;
      };
      admin_cancel_trip: {
        Args: { idempotency_key: string; reason: string; trip_id: string };
        Returns: Json;
      };
      admin_complete_trip: {
        Args: { idempotency_key: string; reason: string; trip_id: string };
        Returns: Json;
      };
      admin_get_driver: { Args: { user_id: string }; Returns: Json };
      admin_get_me: { Args: Record<PropertyKey, never>; Returns: Json };
      admin_list_drivers: {
        Args: { filter: string; page: number; search: string };
        Returns: Json;
      };
      admin_open_document: {
        Args: { document_id: string; side: string };
        Returns: Json;
      };
      admin_review_document: {
        Args: { decision: string; document_id: string; reason: string };
        Returns: undefined;
      };
      admin_review_driver: {
        Args: { decision: string; reason: string; user_id: string };
        Returns: undefined;
      };
      admin_review_vehicle: {
        Args: { decision: string; reason: string; vehicle_id: string };
        Returns: undefined;
      };
      admin_save_staff: {
        Args: {
          active: boolean;
          reason: string;
          role: string;
          user_id: string;
        };
        Returns: undefined;
      };
      admin_set_driver_status: {
        Args: { reason: string; status: string; user_id: string };
        Returns: undefined;
      };
      admin_set_rider_status: {
        Args: { reason: string; status: string; user_id: string };
        Returns: undefined;
      };
      cancel_trip: {
        Args: { idempotency_key: string; reason: string; trip_id: string };
        Returns: Json;
      };
      complete_trip: {
        Args: { far_reason: string; idempotency_key: string; trip_id: string };
        Returns: Json;
      };
      delete_place: { Args: { id: string }; Returns: Json };
      discard_login_code: {
        Args: { code: string; phone: string };
        Returns: undefined;
      };
      driver_cancel_trip: {
        Args: { idempotency_key: string; reason: string; trip_id: string };
        Returns: Json;
      };
      get_account: { Args: Record<PropertyKey, never>; Returns: Json };
      get_active_trip: { Args: { app: string }; Returns: Json };
      get_driver_setup: { Args: Record<PropertyKey, never>; Returns: Json };
      get_saved_places: { Args: Record<PropertyKey, never>; Returns: Json };
      issue_login_code: {
        Args: { phone: string; test_code: string; token: string };
        Returns: string;
      };
      mark_arrived: {
        Args: { far_reason: string; idempotency_key: string; trip_id: string };
        Returns: Json;
      };
      points_in_area: { Args: { points: Json }; Returns: Json };
      redeem_login_code: {
        Args: { code: string; phone: string };
        Returns: Json;
      };
      reject_offer: { Args: { offer_id: string }; Returns: Json };
      request_trip: {
        Args: {
          destination_address: string;
          idempotency_key: string;
          pickup_address: string;
          quote_id: string;
        };
        Returns: Json;
      };
      save_account: {
        Args: {
          app: string;
          display_name: string;
          locale: string;
          privacy_version: string;
          terms_version: string;
        };
        Returns: Json;
      };
      save_document: {
        Args: {
          back_path: string;
          document_date: string;
          front_path: string;
          kind: string;
        };
        Returns: Json;
      };
      save_driver_details: {
        Args: { area: string; date_of_birth: string; full_name: string };
        Returns: Json;
      };
      save_place: {
        Args: {
          address: string;
          id: string;
          kind: string;
          lat: number;
          lon: number;
          name: string;
          place_id: string;
        };
        Returns: Json;
      };
      save_quotes: {
        Args: {
          destination_lat: number;
          destination_lon: number;
          distance_m: number;
          duration_s: number;
          pickup_lat: number;
          pickup_lon: number;
          rider_id: string;
        };
        Returns: Json;
      };
      save_vehicle: {
        Args: {
          colour: string;
          make_model: string;
          plate: string;
          type: string;
          year: number;
        };
        Returns: Json;
      };
      start_document_upload: { Args: { kind: string }; Returns: Json };
      start_place_search: {
        Args: Record<PropertyKey, never>;
        Returns: undefined;
      };
      start_quote: {
        Args: {
          destination_lat: number;
          destination_lon: number;
          pickup_lat: number;
          pickup_lon: number;
        };
        Returns: string;
      };
      start_trip: {
        Args: { idempotency_key: string; trip_id: string };
        Returns: Json;
      };
      submit_onboarding: { Args: Record<PropertyKey, never>; Returns: Json };
    };
    Enums: {
      [_ in never]: never;
    };
    CompositeTypes: {
      [_ in never]: never;
    };
  };
};

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">;

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "api">];

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals;
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R;
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R;
      }
      ? R
      : never
    : never;

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    keyof DefaultSchema["Tables"] | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals;
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I;
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I;
      }
      ? I
      : never
    : never;

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    keyof DefaultSchema["Tables"] | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals;
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U;
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U;
      }
      ? U
      : never
    : never;

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    keyof DefaultSchema["Enums"] | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals;
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never;

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals;
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals;
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never;

export const Constants = {
  api: {
    Enums: {},
  },
} as const;
