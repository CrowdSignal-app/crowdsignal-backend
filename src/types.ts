export type StellarAddress = string;
export type Hex64 = string;

export type RequestStatus =
  | "DRAFT"
  | "FUNDING_PENDING"
  | "OPEN"
  | "EXPIRED"
  | "PAYOUT_PENDING"
  | "PAID"
  | "REFUND_PENDING"
  | "REFUNDED"
  | "FUNDING_FAILED"
  | "PAYOUT_FAILED"
  | "REFUND_FAILED"
  | "RECONCILIATION_REQUIRED";

export type SubmissionStatus =
  "SUBMITTED" | "SELECTED" | "NOT_SELECTED" | "PAID";
export type ChainOperation = "FUND" | "PAYOUT" | "REFUND";
export type ChainTransactionStatus =
  "SUBMITTED" | "CONFIRMED" | "FAILED" | "UNKNOWN";

export type RequestCategory =
  | "shop_open"
  | "road_access"
  | "service_counter"
  | "item_availability"
  | "other";

export interface ProfileRow {
  wallet_address: StellarAddress;
  display_name: string | null;
  created_at: string;
  updated_at: string;
}

export interface RequestRow {
  id: string;
  chain_request_id: Hex64;
  requester_wallet: StellarAddress;
  title: string;
  question: string;
  category: RequestCategory;
  place_name: string;
  location_description: string | null;
  latitude: number | null;
  longitude: number | null;
  radius_meters: number | null;
  evidence_guidance: string | null;
  reward_stroops: number;
  expires_at: string;
  metadata_hash: Hex64;
  status: RequestStatus;
  contract_id: StellarAddress | null;
  funding_tx_hash: Hex64 | null;
  payout_tx_hash: Hex64 | null;
  refund_tx_hash: Hex64 | null;
  selected_submission_id: string | null;
  last_synced_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface SubmissionRow {
  id: string;
  request_id: string;
  contributor_wallet: StellarAddress;
  answer: string;
  explanation: string;
  additional_note: string | null;
  location_shared: boolean;
  latitude: number | null;
  longitude: number | null;
  client_captured_at: string | null;
  submitted_at: string;
  status: SubmissionStatus;
  created_at: string;
  updated_at: string;
}

export interface EvidenceFileRow {
  id: string;
  submission_id: string;
  storage_path: string;
  mime_type: string;
  file_size_bytes: number;
  created_at: string;
}

export interface ChainTransactionRow {
  id: string;
  request_id: string;
  operation: ChainOperation;
  tx_hash: Hex64;
  status: ChainTransactionStatus;
  ledger: number | null;
  error_message: string | null;
  created_at: string;
  updated_at: string;
}

export interface WalletAuthChallengeRow {
  id: string;
  wallet_address: StellarAddress;
  nonce: string;
  message: string;
  expires_at: string;
  consumed_at: string | null;
  created_at: string;
}

export interface Database {
  public: {
    Tables: {
      profiles: {
        Row: ProfileRow;
        Insert: Pick<ProfileRow, "wallet_address"> &
          Partial<Pick<ProfileRow, "display_name">>;
        Update: Partial<Pick<ProfileRow, "display_name">>;
      };
      requests: {
        Row: RequestRow;
        Insert: Pick<
          RequestRow,
          | "chain_request_id"
          | "requester_wallet"
          | "title"
          | "question"
          | "category"
          | "place_name"
          | "reward_stroops"
          | "expires_at"
          | "metadata_hash"
        > &
          Partial<
            Pick<
              RequestRow,
              | "location_description"
              | "latitude"
              | "longitude"
              | "radius_meters"
              | "evidence_guidance"
              | "status"
              | "contract_id"
            >
          >;
        Update: Partial<
          Pick<
            RequestRow,
            | "title"
            | "question"
            | "place_name"
            | "location_description"
            | "evidence_guidance"
            | "status"
            | "contract_id"
            | "funding_tx_hash"
            | "last_synced_at"
          >
        >;
      };
      submissions: {
        Row: SubmissionRow;
        Insert: Pick<
          SubmissionRow,
          "request_id" | "contributor_wallet" | "answer" | "explanation"
        > &
          Partial<
            Pick<
              SubmissionRow,
              | "additional_note"
              | "location_shared"
              | "latitude"
              | "longitude"
              | "client_captured_at"
            >
          >;
        Update: Record<string, never>;
      };
      evidence_files: {
        Row: EvidenceFileRow;
        Insert: Pick<
          EvidenceFileRow,
          "submission_id" | "storage_path" | "mime_type" | "file_size_bytes"
        >;
        Update: Record<string, never>;
      };
      chain_transactions: {
        Row: ChainTransactionRow;
        Insert: Pick<
          ChainTransactionRow,
          "request_id" | "operation" | "tx_hash"
        > &
          Partial<
            Pick<ChainTransactionRow, "status" | "ledger" | "error_message">
          >;
        Update: Partial<
          Pick<ChainTransactionRow, "status" | "ledger" | "error_message">
        >;
      };
      wallet_auth_challenges: {
        Row: WalletAuthChallengeRow;
        Insert: Pick<
          WalletAuthChallengeRow,
          "wallet_address" | "nonce" | "message" | "expires_at"
        > &
          Partial<Pick<WalletAuthChallengeRow, "consumed_at">>;
        Update: Partial<Pick<WalletAuthChallengeRow, "consumed_at">>;
      };
    };
    Functions: {
      current_wallet_address: {
        Args: Record<string, never>;
        Returns: string | null;
      };
      is_valid_stellar_address: { Args: { addr: string }; Returns: boolean };
      owns_request: { Args: { request_uuid: string }; Returns: boolean };
      owns_submission: { Args: { submission_uuid: string }; Returns: boolean };
      can_read_submission: {
        Args: { submission_uuid: string };
        Returns: boolean;
      };
      can_read_evidence_object: {
        Args: { object_name: string };
        Returns: boolean;
      };
      can_insert_evidence_object: {
        Args: { object_name: string };
        Returns: boolean;
      };
    };
  };
}
