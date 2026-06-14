//! Shared block/transaction types for the be-agentic chain.
//!
//! This is a deliberately minimal scaffold. The real `Block`/`Transaction`
//! types and their `commonware-codec` `Encode`/`Decode` impls are built by
//! the epics tracked in GitHub Issues (see `specs/prd.md`). Keeping the
//! crate small but compiling gives the agents a real base to build into.

/// Block height (number of blocks since genesis).
pub type Height = u64;

/// A placeholder for the chain's block type, fleshed out by the
/// `types`/`chain` epic. Exists so the workspace compiles from day one.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BlockStub {
    pub height: Height,
}

impl BlockStub {
    pub fn genesis() -> Self {
        Self { height: 0 }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn genesis_is_height_zero() {
        assert_eq!(BlockStub::genesis().height, 0);
    }
}
