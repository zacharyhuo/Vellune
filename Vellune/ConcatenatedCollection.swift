/// A random-access view over two arrays that does not allocate combined storage.
nonisolated struct ConcatenatedCollection<Element>: RandomAccessCollection {
  private let leading: [Element]
  private let trailing: [Element]

  init(_ leading: [Element], _ trailing: [Element]) {
    self.leading = leading
    self.trailing = trailing
  }

  var startIndex: Int { 0 }
  var endIndex: Int { leading.count + trailing.count }

  subscript(position: Int) -> Element {
    precondition(position >= startIndex && position < endIndex, "Index out of bounds")
    if position < leading.count {
      return leading[position]
    }
    return trailing[position - leading.count]
  }
}

extension ConcatenatedCollection: Equatable where Element: Equatable {}
