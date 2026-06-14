//! Shared block/transaction types for the be-agentic chain.
//!
//! Defines the core on-chain data: [`Transaction`], [`Block`], and a stable
//! content [`Digest`]. All wire serialization goes through `commonware-codec`
//! (`Write` / `Read` / `EncodeSize`); the content hash is SHA-256 over the
//! codec encoding, so it is deterministic across runs and platforms.

use bytes::{Buf, BufMut};
use commonware_codec::{
    Encode, EncodeSize, Error, FixedSize, RangeCfg, Read, ReadExt, ReadRangeExt, Write,
};
use sha2::{Digest as _, Sha256};

/// Block height: the number of blocks between this block and genesis.
pub type Height = u64;

/// Upper bound on the number of transactions decoded from an untrusted block.
///
/// Bounds allocation when reading peer-supplied bytes (`commonware-codec`
/// requires a length limit for variable-size collections).
pub const MAX_TRANSACTIONS_PER_BLOCK: usize = 65_536;

/// Upper bound on a single transaction's payload length when decoding.
pub const MAX_TRANSACTION_PAYLOAD: usize = 1 << 20; // 1 MiB

/// A 32-byte content hash (SHA-256). `Default` is the all-zero digest, used as
/// the parent pointer of [`Block::genesis`].
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub struct Digest([u8; Digest::SIZE]);

impl Digest {
    /// Width of the digest in bytes.
    pub const SIZE: usize = 32;

    /// Borrow the raw bytes.
    pub fn as_bytes(&self) -> &[u8; Digest::SIZE] {
        &self.0
    }
}

impl From<[u8; Digest::SIZE]> for Digest {
    fn from(bytes: [u8; Digest::SIZE]) -> Self {
        Self(bytes)
    }
}

impl Write for Digest {
    fn write(&self, buf: &mut impl BufMut) {
        self.0.write(buf);
    }
}

impl FixedSize for Digest {
    const SIZE: usize = <[u8; Digest::SIZE]>::SIZE;
}

impl Read for Digest {
    type Cfg = ();

    fn read_cfg(buf: &mut impl Buf, _: &Self::Cfg) -> Result<Self, Error> {
        Ok(Self(<[u8; Digest::SIZE]>::read(buf)?))
    }
}

/// A single transaction: an opaque payload tagged with a sender-chosen nonce.
///
/// The chain treats the payload as uninterpreted bytes; higher layers give it
/// meaning. The nonce keeps otherwise-identical payloads distinct.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Transaction {
    nonce: u64,
    payload: Vec<u8>,
}

impl Transaction {
    /// Construct a transaction from its `nonce` and opaque `payload`.
    pub fn new(nonce: u64, payload: Vec<u8>) -> Self {
        Self { nonce, payload }
    }

    /// The transaction's nonce.
    pub fn nonce(&self) -> u64 {
        self.nonce
    }

    /// The transaction's opaque payload bytes.
    pub fn payload(&self) -> &[u8] {
        &self.payload
    }
}

impl Write for Transaction {
    fn write(&self, buf: &mut impl BufMut) {
        self.nonce.write(buf);
        self.payload.write(buf);
    }
}

impl EncodeSize for Transaction {
    fn encode_size(&self) -> usize {
        self.nonce.encode_size() + self.payload.encode_size()
    }
}

impl Read for Transaction {
    type Cfg = ();

    fn read_cfg(buf: &mut impl Buf, _: &Self::Cfg) -> Result<Self, Error> {
        let nonce = u64::read(buf)?;
        let payload = Vec::<u8>::read_range(buf, ..=MAX_TRANSACTION_PAYLOAD)?;
        Ok(Self { nonce, payload })
    }
}

/// A block: a height, a pointer to its parent, a timestamp, and its payload of
/// transactions. The genesis block has height 0 and an all-zero parent.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Block {
    height: Height,
    parent_digest: Digest,
    timestamp: u64,
    transactions: Vec<Transaction>,
}

impl Block {
    /// Construct a block from its parts.
    pub fn new(
        height: Height,
        parent_digest: Digest,
        timestamp: u64,
        transactions: Vec<Transaction>,
    ) -> Self {
        Self {
            height,
            parent_digest,
            timestamp,
            transactions,
        }
    }

    /// The genesis block: height 0, zero parent, no transactions.
    pub fn genesis() -> Self {
        Self {
            height: 0,
            parent_digest: Digest::default(),
            timestamp: 0,
            transactions: Vec::new(),
        }
    }

    /// This block's height.
    pub fn height(&self) -> Height {
        self.height
    }

    /// Whether this is the genesis block (height 0).
    pub fn is_genesis(&self) -> bool {
        self.height == 0
    }

    /// The digest of this block's parent.
    pub fn parent_digest(&self) -> Digest {
        self.parent_digest
    }

    /// This block's timestamp.
    pub fn timestamp(&self) -> u64 {
        self.timestamp
    }

    /// This block's transactions.
    pub fn transactions(&self) -> &[Transaction] {
        &self.transactions
    }

    /// SHA-256 over the block's codec encoding.
    ///
    /// Deterministic across runs and platforms: the encoding is canonical and
    /// covers every field, so equal blocks hash equally and any field change
    /// changes the digest.
    pub fn digest(&self) -> Digest {
        let mut hasher = Sha256::new();
        hasher.update(self.encode());
        Digest(hasher.finalize().into())
    }

    /// Whether `self` is a valid direct child of `parent`: its height is
    /// exactly one greater and its parent pointer is `parent`'s digest.
    pub fn is_valid_child_of(&self, parent: &Block) -> bool {
        self.height == parent.height + 1 && self.parent_digest == parent.digest()
    }
}

impl Write for Block {
    fn write(&self, buf: &mut impl BufMut) {
        self.height.write(buf);
        self.parent_digest.write(buf);
        self.timestamp.write(buf);
        self.transactions.write(buf);
    }
}

impl EncodeSize for Block {
    fn encode_size(&self) -> usize {
        self.height.encode_size()
            + self.parent_digest.encode_size()
            + self.timestamp.encode_size()
            + self.transactions.encode_size()
    }
}

impl Read for Block {
    type Cfg = ();

    fn read_cfg(buf: &mut impl Buf, _: &Self::Cfg) -> Result<Self, Error> {
        let height = u64::read(buf)?;
        let parent_digest = Digest::read(buf)?;
        let timestamp = u64::read(buf)?;
        let transactions =
            Vec::<Transaction>::read_cfg(buf, &(RangeCfg::new(..=MAX_TRANSACTIONS_PER_BLOCK), ()))?;
        Ok(Self {
            height,
            parent_digest,
            timestamp,
            transactions,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use commonware_codec::{DecodeExt, Encode};

    fn sample_tx(nonce: u64) -> Transaction {
        Transaction::new(nonce, vec![nonce as u8; 4])
    }

    #[test]
    fn transaction_round_trips() {
        let tx = sample_tx(7);
        let bytes = tx.encode();
        let decoded = Transaction::decode(bytes).expect("decode tx");
        assert_eq!(tx, decoded);
    }

    #[test]
    fn block_round_trips() {
        let genesis = Block::genesis();
        let block = Block::new(
            genesis.height() + 1,
            genesis.digest(),
            42,
            vec![sample_tx(1), sample_tx(2)],
        );
        let bytes = block.encode();
        let decoded = Block::decode(bytes).expect("decode block");
        assert_eq!(block, decoded);
    }

    #[test]
    fn empty_block_round_trips() {
        let block = Block::genesis();
        let bytes = block.encode();
        let decoded = Block::decode(bytes).expect("decode genesis");
        assert_eq!(block, decoded);
    }

    #[test]
    fn digest_is_deterministic() {
        let block = Block::new(3, Digest::default(), 100, vec![sample_tx(9)]);
        assert_eq!(block.digest(), block.digest());

        // Same content, separately constructed, must hash identically.
        let twin = Block::new(3, Digest::default(), 100, vec![sample_tx(9)]);
        assert_eq!(block.digest(), twin.digest());
    }

    #[test]
    fn digest_changes_with_content() {
        let base = Block::new(3, Digest::default(), 100, vec![sample_tx(9)]);
        let diff_height = Block::new(4, Digest::default(), 100, vec![sample_tx(9)]);
        let diff_ts = Block::new(3, Digest::default(), 101, vec![sample_tx(9)]);
        let diff_txs = Block::new(3, Digest::default(), 100, vec![sample_tx(8)]);

        assert_ne!(base.digest(), diff_height.digest());
        assert_ne!(base.digest(), diff_ts.digest());
        assert_ne!(base.digest(), diff_txs.digest());
    }

    #[test]
    fn genesis_has_height_zero_and_zero_parent() {
        let genesis = Block::genesis();
        assert_eq!(genesis.height(), 0);
        assert_eq!(genesis.parent_digest(), Digest::default());
    }

    #[test]
    fn is_genesis_true_only_at_height_zero() {
        assert!(Block::genesis().is_genesis());

        let child = Block::new(1, Block::genesis().digest(), 1, vec![]);
        assert!(!child.is_genesis());
    }

    #[test]
    fn child_links_to_parent() {
        let genesis = Block::genesis();
        let child = Block::new(1, genesis.digest(), 1, vec![]);
        assert!(child.is_valid_child_of(&genesis));
    }

    #[test]
    fn wrong_parent_digest_is_rejected() {
        let genesis = Block::genesis();
        let child = Block::new(1, Digest::default(), 1, vec![]);
        // Genesis digest is not the zero digest, so this must fail.
        assert!(!child.is_valid_child_of(&genesis));
    }

    #[test]
    fn non_monotonic_height_is_rejected() {
        let genesis = Block::genesis();
        let same_height = Block::new(0, genesis.digest(), 1, vec![]);
        let skipped = Block::new(2, genesis.digest(), 1, vec![]);
        assert!(!same_height.is_valid_child_of(&genesis));
        assert!(!skipped.is_valid_child_of(&genesis));
    }
}
