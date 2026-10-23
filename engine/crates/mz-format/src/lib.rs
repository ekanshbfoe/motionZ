//! The motionZ project format (ADR-0008).
//!
//! - [`codec`]: document ↔ canonical JSON bytes, with version checks and step-wise migrations.
//! - [`validate`]: repairs and reports problems in decoded documents (duplicate ids, dangling
//!   references, invalid spans).
//! - [`fsio`]: crash-safe saves (write temporary file, fsync, rename, fsync directory).
//! - [`package`]: `.mzp` zip packages holding a document and its media.

pub mod codec;
pub mod error;
pub mod fsio;
pub mod migrate;
pub mod package;
pub mod validate;

pub use codec::{decode, encode};
pub use error::FormatError;
pub use validate::{validate_and_repair, Issue};
